import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/field_value.dart';
import '../../base/focus_ring.dart';
import '../../base/in_view.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/reader_focus.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'form_engine.dart';

/// The focus of the summary.
class FormSummaryController {
  final FocusNode _node = FocusNode(debugLabel: 'form summary', skipTraversal: true);
  final GlobalKey _area = GlobalKey();
  final GlobalKey _title = GlobalKey();

  /// True when the summary or an error in it has the focus.
  bool get hasFocus => _node.hasFocus;

  /// Moves the focus to the summary, and brings its title into view with no motion.
  void show({required double margin}) {
    final area = _area.currentContext;
    final title = _title.currentContext;
    if (area == null || title == null) return;
    _node.requestFocus();
    unawaited(bringIntoView(area, margin: margin, animate: false));
    // An area that is higher than the view can stay with its middle in view.
    unawaited(bringIntoView(title, margin: margin + _inset(area, title), animate: false));
    // On a phone, the keyboard focus does not move the screen reader.
    moveReaderTo(area);
  }

  /// The distance from the top edge of the area to its title.
  static double _inset(BuildContext area, BuildContext title) =>
      (title.findRenderObject()! as RenderBox).localToGlobal(Offset.zero, ancestor: area.findRenderObject()).dy;

  /// Takes the focus from an error that is not in [problems].
  void keepFocus(List<FormProblem> problems) {
    final row = primaryFocus?.context?.findAncestorWidgetOfExactType<_Row>();
    if (row != null && !problems.any((problem) => problem.field == row.problem.field)) _node.requestFocus();
  }

  /// Ends the controller.
  void dispose() => _node.dispose();
}

/// The list of the errors above the first field.
class FormSummary extends StatelessWidget {
  /// Shows [problems] below [title].
  const FormSummary({
    super.key,
    required this.controller,
    required this.title,
    required this.problems,
    required this.onPressed,
  });

  /// The focus.
  final FormSummaryController controller;

  /// The number of the fields to correct, as a text.
  final String title;

  /// The errors.
  final List<FormProblem> problems;

  /// Moves the focus to a field.
  final ValueChanged<FormEntry> onPressed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = FormGeometry(mono);
    final titleStyle = textStyleOf(
      context,
      MonoTextSize.body,
      color: mono.color.fgStrong,
      weight: mono.fontWeight.strong,
    );
    final line = MediaQuery.textScalerOf(context).scale(titleStyle.fontSize!) * titleStyle.height!;
    final isStill = reducedMotionOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: isStill ? 1 : 0, end: 1),
      duration: isStill ? Duration.zero : mono.duration.fast,
      curve: mono.easing.standard,
      // The focus of a screen reader comes after the first frame, when the summary is still clear.
      builder: (context, opacity, child) => Opacity(opacity: opacity, alwaysIncludeSemantics: true, child: child),
      child: Focus(
        focusNode: controller._node,
        includeSemantics: false,
        child: ListenableBuilder(
          listenable: controller._node,
          // The name and the focus are one node.
          builder: (context, child) => Semantics(
            key: controller._area,
            container: true,
            explicitChildNodes: true,
            focusable: true,
            focused: controller._node.hasPrimaryFocus,
            label: title,
            child: FocusRing(
              show: controller._node.hasPrimaryFocus && LastInput.isKey,
              radius: mono.radius.lg,
              child: child!,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: mono.color.dangerSoft,
              borderRadius: BorderRadius.circular(mono.radius.lg),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: geometry.summaryPaddingInline,
                vertical: geometry.summaryPaddingBlock,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: geometry.summaryIconGap,
                children: [
                  ExcludeSemantics(
                    child: SizedBox(
                      height: math.max(line, mono.size.icon),
                      child: Center(
                        child: MonoIcon(MonoIcons.error, size: mono.size.icon, color: mono.color.dangerText),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // The name of the group is the title.
                        ExcludeSemantics(
                          key: controller._title,
                          child: DirectedText(title, style: titleStyle),
                        ),
                        for (final (index, problem) in problems.indexed)
                          _Row(problem, key: ValueKey(problem.field ?? index), onPressed: onPressed),
                      ],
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

/// One error: a button that goes to its field, or only a text.
class _Row extends StatelessWidget {
  const _Row(this.problem, {super.key, required this.onPressed});

  final FormProblem problem;
  final ValueChanged<FormEntry> onPressed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final style = textStyleOf(context, MonoTextSize.small, color: mono.color.fg2);
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    // One line is as high as the target of the density.
    final padding = EdgeInsets.symmetric(vertical: math.max(0, (mono.size.targetMin - line) / 2));
    final field = problem.field;
    if (field == null) {
      return Padding(
        padding: padding,
        child: Semantics(container: true, child: DirectedText(problem.text, style: style)),
      );
    }
    return Pressable(
      source: 'form',
      moment: null,
      target: false,
      // A screen reader makes a pause between the name and the error.
      label: '${problem.label}, ${problem.text}',
      onPressed: () => onPressed(field),
      builder: (context, state) => FocusRing(
        show: state.ring,
        radius: mono.radius.sm,
        child: Opacity(
          opacity: state.pressed ? mono.opacity.linkPressed : 1,
          child: Padding(
            padding: padding,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: problem.label,
                    style: TextStyle(
                      color: mono.color.fgStrong,
                      fontWeight: mono.fontWeight.strong,
                      decoration: TextDecoration.underline,
                      decorationColor: state.hovered ? mono.color.fgStrong : mono.color.fgMuted,
                    ),
                  ),
                  TextSpan(text: ' ${problem.text}'),
                ],
              ),
              style: style,
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/action_space.dart';
import '../../base/field_value.dart';
import '../../base/focus_ring.dart';
import '../../base/held_size.dart';
import '../../base/motion.dart';
import '../../base/press_scale.dart';
import '../../base/pressable.dart';
import '../../base/spinner.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'button_look.dart';

export 'button_look.dart' show MonoButtonSize;

/// The look of a button.
enum MonoButtonVariant {
  /// The main action. A screen has one.
  primary,

  /// The default.
  secondary,

  /// An action next to a primary action.
  outline,

  /// An action in a toolbar or in a row.
  ghost,

  /// An action that removes data. Ask the user before the action.
  destructive,

  /// An action in the look of a link. It has no loading state.
  link,
}

/// Starts an action.
///
/// The label is a verb: Save, or Mark as shipped. A control with only an icon is a `MonoIconButton`.
///
/// ```dart
/// MonoButton(
///   variant: MonoButtonVariant.primary,
///   loading: isSaving,
///   loadingLabel: 'Saving',
///   onPressed: save,
///   child: const Text('Save'),
/// )
/// ```
class MonoButton extends StatelessWidget {
  /// Makes a button. A null [onPressed] disables it.
  const MonoButton({
    super.key,
    required this.onPressed,
    this.variant = MonoButtonVariant.secondary,
    this.size = MonoButtonSize.md,
    this.block = false,
    this.startIcon,
    this.endIcon,
    this.loading = false,
    this.loadingLabel,
    this.disabledReason,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    required this.child,
  }) : _submits = false,
       action = null,
       validate = true,
       enabled = true,
       assert(variant != MonoButtonVariant.link || !loading, 'A link button has no loading state');

  /// Makes a button that sends the form around it.
  const MonoButton.submit({
    super.key,
    this.action,
    this.validate = true,
    this.enabled = true,
    this.onPressed,
    this.variant = MonoButtonVariant.primary,
    this.size = MonoButtonSize.md,
    this.block = false,
    this.startIcon,
    this.endIcon,
    this.loading = false,
    this.loadingLabel,
    this.disabledReason,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    required this.child,
  }) : _submits = true,
       assert(variant != MonoButtonVariant.link || !loading, 'A link button has no loading state');

  final bool _submits;

  /// The action. The moment press comes first.
  final VoidCallback? onPressed;

  /// The name of the action, which goes with the data of the form. Only [MonoButton.submit] has it.
  final String? action;

  /// False sends the form with no check, for example to save a draft. Only [MonoButton.submit] has it.
  final bool validate;

  /// False disables a [MonoButton.submit].
  final bool enabled;

  /// The look.
  final MonoButtonVariant variant;

  /// The height of the density.
  final MonoButtonSize size;

  /// True takes the full width of the container. The button must have a parent with a limited width.
  final bool block;

  /// An icon at the start side, also called leading. A screen reader does not read it.
  final Widget? startIcon;

  /// An icon at the end side, also called trailing.
  final Widget? endIcon;

  /// True while the action is in progress. The button keeps its look, its width, and the focus.
  final bool loading;

  /// The activity, for example "Saving". Give it also while [loading] is false: the button then has the width for it.
  ///
  /// Null: the button keeps the width of its label, and it shows the word Loading only if there is space. A screen reader always
  /// gets the activity.
  final String? loadingLabel;

  /// The cause of the disabled state, for a screen reader. Also show the cause on the screen.
  final String? disabledReason;

  /// The focus of the button.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  /// A different name for a screen reader, when the label is not sufficient.
  final String? semanticLabel;

  /// The label.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ButtonGeometry(mono);
    final words = MonoLocalizations.of(context);
    final activity = loadingLabel ?? words.buttonLoading;
    final isLink = variant == MonoButtonVariant.link;
    final form = _submits ? FormScope.maybeOf(context) : null;
    assert(!_submits || form != null || this.onPressed != null, 'MonoButton.submit needs a MonoForm around it');
    final onPressed = !_submits
        ? this.onPressed
        : enabled
        ? () {
            this.onPressed?.call();
            form?.submit(action: action, validate: validate);
          }
        : null;
    final padding = EdgeInsets.symmetric(
      horizontal: isLink
          ? geometry.linkPadding
          : switch (size) {
              MonoButtonSize.sm => geometry.smPadding,
              MonoButtonSize.md => geometry.mdPadding,
              MonoButtonSize.lg => geometry.lgPadding,
            },
      vertical: size == MonoButtonSize.lg ? mono.space.x1 : mono.space.x05,
    );
    return Pressable(
      source: 'button',
      onPressed: onPressed,
      busy: loading,
      focusNode: focusNode,
      autofocus: autofocus,
      label: loading ? activity : semanticLabel,
      value: loading ? words.commonBusy : null,
      hint: onPressed == null && !loading ? joinSpoken(context, [disabledReason]) : null,
      builder: (context, state) {
        final look = ButtonLook.of(mono, variant, state);
        final style = textStyleOf(
          context,
          size == MonoButtonSize.sm ? MonoTextSize.small : MonoTextSize.body,
          weight: buttonWeight(mono, variant),
        );
        final radius = mono.radius.md;
        return PressScale(
          // A link has no scale. Its opacity changes.
          pressed: state.pressed && !isLink,
          child: SmoothOpacity(
            // While it loads, the button keeps its look, also when the app takes the action away.
            opacity: !state.enabled && !loading
                ? mono.opacity.disabled
                : state.pressed && isLink
                ? mono.opacity.linkPressed
                : 1,
            child: FocusRing(
              show: state.ring,
              radius: radius,
              child: SmoothBox(
                decoration: BoxDecoration(
                  color: look.fill,
                  borderRadius: BorderRadius.circular(radius),
                  border: Border.all(color: look.border, width: geometry.border),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(buttonHeight(mono, size), ActionSpace.of(context)),
                    minWidth: block ? double.infinity : 0,
                  ),
                  child: Padding(
                    padding: padding + EdgeInsets.symmetric(horizontal: geometry.border),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Smooth<TextStyle>(
                        value: style.copyWith(
                          color: look.label,
                          decoration: isLink && state.hovered ? TextDecoration.underline : TextDecoration.none,
                        ),
                        lerp: TextStyle.lerp,
                        builder: (context, style, child) => ButtonContent(style: style, child: child!),
                        child: IconSize(size: mono.size.icon, child: _content(geometry, activity)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _content(ButtonGeometry geometry, String activity) {
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: geometry.iconGap,
      children: [
        if (startIcon case final icon?) ExcludeSemantics(child: icon),
        Flexible(child: child),
        if (endIcon case final icon?) ExcludeSemantics(child: icon),
      ],
    );
    if (!loading && loadingLabel == null) return label;
    final spinner = Spinner(stroke: geometry.spinnerStroke, delayed: false);
    final progress = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: geometry.iconGap,
      children: [
        spinner,
        Flexible(child: Text(activity)),
      ],
    );
    if (loadingLabel == null) {
      return HeldSize(
        others: [label],
        child: Positioned.fill(
          child: _IfItFits(text: activity, more: geometry.iconGap, other: spinner, child: progress),
        ),
      );
    }
    return HeldSize(others: [if (loading) label else progress], child: loading ? progress : label);
  }
}

/// Shows [child] when an icon, [more], and [text] in one line fit in the width, else [other].
class _IfItFits extends StatelessWidget {
  const _IfItFits({required this.text, required this.more, required this.other, required this.child});

  final String text;
  final double more;
  final Widget other;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final line = TextPainter(
      text: TextSpan(text: text, style: MediaQuery.boldTextOf(context) ? style.merge(_bold) : style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = context.mono.size.icon + more + line.width.ceil();
    line.dispose();
    return LayoutBuilder(
      builder: (context, space) => width <= space.maxWidth
          ? Center(child: child)
          // The label can be narrower than the spinner.
          : OverflowBox(minWidth: 0, minHeight: 0, maxWidth: double.infinity, maxHeight: double.infinity, child: other),
    );
  }

  static const TextStyle _bold = TextStyle(fontWeight: FontWeight.bold);
}

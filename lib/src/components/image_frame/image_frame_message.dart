import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../button/button_look.dart';
import '../icon_button/icon_button.dart';
import '../progress/spinner.dart';

TextStyle _style(BuildContext context) => textStyleOf(context, MonoTextSize.caption, color: context.mono.color.fgMuted);

/// The style that [Text] makes from [style], with the bold text, the line height, and the spaces of the user.
TextStyle _shown(BuildContext context, TextStyle style) => partStyleOf(context, style).copyWith(
  height: MediaQuery.maybeLineHeightScaleFactorOverrideOf(context),
  letterSpacing: MediaQuery.maybeLetterSpacingOverrideOf(context),
  wordSpacing: MediaQuery.maybeWordSpacingOverrideOf(context),
);

/// The action has its target around it.
double _actionHeight(MonoTokens mono) => math.max(buttonHeight(mono, MonoButtonSize.sm), mono.size.targetMin);

/// True when [text] and [parts] with their gaps are in [frame]. The parts are the heights of the sign and of the action.
bool _fits(BuildContext context, Size frame, String text, List<double> parts, {String? action}) {
  final geometry = ImageFrameGeometry(context.mono);
  if (frame.width < geometry.compactBelowWidth) return false;
  final width = frame.width - 2 * geometry.messagePadding;
  double height(String text, TextStyle style, double width) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: _shown(context, style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout(maxWidth: math.max(0, width));
    // A word that is wider than the frame.
    final result = painter.minIntrinsicWidth > width ? double.infinity : painter.height;
    painter.dispose();
    return result;
  }

  var all = height(text, _style(context), width);
  if (action != null) {
    final mono = context.mono;
    final button = ButtonGeometry(mono);
    final space = width - 2 * (button.smPadding + button.border);
    all += math.max(
      _actionHeight(mono),
      height(action, textStyleOf(context, MonoTextSize.small, weight: mono.fontWeight.strong), space) + mono.space.x1,
    );
  }
  for (final part in parts) {
    all += part;
  }
  all += geometry.messageGap * (parts.length + (action == null ? 0 : 1)) + 2 * geometry.messagePadding;
  return all <= frame.height;
}

class _Message extends StatelessWidget {
  const _Message({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final geometry = ImageFrameGeometry(context.mono);
    return Padding(
      padding: EdgeInsets.all(children.length > 1 ? geometry.messagePadding : 0),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: geometry.messageGap, children: children),
    );
  }
}

/// The message of an image that cannot load: a sign, a text, and an action. A frame with no space for the text shows only
/// the action, with its name for a screen reader and in a tooltip.
class FailedMessage extends StatelessWidget {
  /// Makes the message for a [frame].
  const FailedMessage({
    super.key,
    required this.text,
    required this.action,
    required this.onRetry,
    required this.focusNode,
    required this.frame,
  });

  /// The problem.
  final String text;

  /// The name of the action.
  final String action;

  /// The action.
  final VoidCallback onRetry;

  /// The focus of the action.
  final FocusNode focusNode;

  /// The size of the frame.
  final Size frame;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ImageFrameGeometry(mono);
    final sign = geometry.signSize;
    final hasSign = _fits(context, frame, text, [sign], action: action);
    if (!hasSign && !_fits(context, frame, text, const [], action: action)) {
      return Center(
        child: MonoIconButton(
          label: action,
          icon: const MonoIcon(MonoIcons.retry),
          variant: MonoIconButtonVariant.secondary,
          size: MonoButtonSize.sm,
          focusNode: focusNode,
          onPressed: onRetry,
        ),
      );
    }
    return _Message(
      children: [
        if (hasSign) const _FailedSign(),
        Column(
          // The gap goes to the look of the button, and not to its target.
          spacing: geometry.messageGap - (_actionHeight(mono) - buttonHeight(mono, MonoButtonSize.sm)) / 2,
          children: [
            Text(text, textAlign: TextAlign.center, style: _style(context)),
            MonoButton(size: MonoButtonSize.sm, focusNode: focusNode, onPressed: onRetry, child: Text(action)),
          ],
        ),
      ],
    );
  }
}

/// The message of an image that the system prepares: a spinner and a text. The spinner tells the text to a screen reader.
class ProcessingMessage extends StatelessWidget {
  /// Makes the message for a [frame].
  const ProcessingMessage({super.key, required this.text, required this.frame});

  /// The activity.
  final String text;

  /// The size of the frame.
  final Size frame;

  @override
  Widget build(BuildContext context) {
    final size = ImageFrameGeometry(context.mono).spinnerSize;
    return _Message(
      children: [
        MonoSpinner(label: text, size: size, color: context.mono.color.fgMuted),
        if (_fits(context, frame, text, [size]))
          ExcludeSemantics(
            child: Text(text, textAlign: TextAlign.center, style: _style(context)),
          ),
      ],
    );
  }
}

/// The icon of an image with a line through it.
class _FailedSign extends StatelessWidget {
  const _FailedSign();

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final size = ImageFrameGeometry(mono).signSize;
    return ExcludeSemantics(
      child: CustomPaint(
        foregroundPainter: _LinePainter(mono.color.fgMuted),
        child: MonoIcon(MonoIcons.image, size: size, color: mono.color.fgMuted),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // The grid of the icons: 24, with a line of 1.75.
    final unit = size.width / 24;
    canvas.drawLine(
      Offset(3 * unit, 3 * unit),
      Offset(21 * unit, 21 * unit),
      Paint()
        ..color = color
        ..strokeWidth = 1.75 * unit
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) => oldDelegate.color != color;
}

import 'package:flutter/widgets.dart';

import '../icons/icon_data.dart';
import '../icons/icons.g.dart';
import '../icons/mono_icon.dart';
import '../theme/mono_theme.dart';
import '../tokens/geometry.g.dart';
import '../tokens/tokens.g.dart';
import 'directed_text.dart';
import 'field_value.dart';
import 'motion.dart';
import 'text_style.dart';

/// The line below a field: the error, else the warning, else the cause of the disabled state, else the help text.
///
/// The error and the warning have an icon before the text, and they fade in for 150 ms. The line has no semantics: the
/// field reads it as its description (see `spokenField`). A new error is a status message, thus the line has a live region
/// for it.
class MessageLine extends StatelessWidget {
  /// Shows the first text that is not null.
  const MessageLine({
    super.key,
    this.error,
    this.warning,
    this.disabledReason,
    this.help,
    this.enabled = true,
    this.size = MonoTextSize.small,
  });

  /// The error. A disabled field shows no error.
  final String? error;

  /// The warning. The value is permitted.
  final String? warning;

  /// The cause of the disabled state. It shows only while [enabled] is false.
  final String? disabledReason;

  /// The help text.
  final String? help;

  /// The state of the field.
  final bool enabled;

  /// The text size.
  final MonoTextSize size;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = TextFieldGeometry(mono);
    final (kind, text, color) = switch (this) {
      MessageLine(:final error?, enabled: true) => ('error', error, mono.color.dangerText),
      MessageLine(:final warning?, enabled: true) => ('warning', warning, mono.color.warningText),
      MessageLine(:final disabledReason?, enabled: false) => ('reason', disabledReason, mono.color.fgMuted),
      MessageLine(:final help?) => ('help', help, mono.color.fgMuted),
      _ => ('none', '', mono.color.fgMuted),
    };
    if (kind == 'none') return const SizedBox.shrink();
    final MonoIconData? icon = switch (kind) {
      'error' => MonoIcons.error,
      'warning' => MonoIcons.warning,
      _ => null,
    };
    final style = textStyleOf(context, size, color: color);
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    if (icon == null) {
      return ExcludeSemantics(
        key: ValueKey(kind),
        child: DirectedText(text, style: style),
      );
    }
    return FadeInOnce(
      key: ValueKey(kind),
      child: StatusText(
        text: text,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: geometry.errorIconGap,
          children: [
            SizedBox(
              height: line,
              child: Center(
                child: MonoIcon(icon, size: geometry.errorIcon, color: color),
              ),
            ),
            Flexible(child: DirectedText(text, style: style)),
          ],
        ),
      ),
    );
  }
}

/// A text that a screen reader tells when it comes or changes.
///
/// After a send with errors, the summary of the form tells the number of the errors, and the fields tell nothing at that time.
class StatusText extends StatefulWidget {
  /// Makes the text. A screen reader reads [text] in place of [child].
  const StatusText({super.key, required this.text, required this.child});

  /// The text for a screen reader.
  final String text;

  /// The look of the text.
  final Widget child;

  @override
  State<StatusText> createState() => _StatusTextState();
}

class _StatusTextState extends State<StatusText> {
  // It stays the same for one text. A text that becomes live later would speak then.
  late bool _isLive;

  void _look() => _isLive = !isFormQuiet(context);

  @override
  void initState() {
    super.initState();
    _look();
  }

  @override
  void didUpdateWidget(StatusText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _look();
  }

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, liveRegion: _isLive, label: widget.text, excludeSemantics: true, child: widget.child);
}

/// Fades its child in when it comes into the tree.
class FadeInOnce extends StatefulWidget {
  /// Fades [child] in for [duration] when [active] is true.
  const FadeInOnce({super.key, this.active = true, this.duration, required this.child});

  /// False shows the child at once.
  final bool active;

  /// The time. The default is `duration.fast`.
  final Duration? duration;

  /// The content.
  final Widget child;

  @override
  State<FadeInOnce> createState() => _FadeInOnceState();
}

class _FadeInOnceState extends State<FadeInOnce> {
  late bool _shows = !widget.active;

  @override
  void initState() {
    super.initState();
    if (_shows) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _shows = true);
    });
  }

  @override
  Widget build(BuildContext context) =>
      SmoothOpacity(opacity: _shows ? 1 : 0, duration: widget.duration, child: widget.child);
}

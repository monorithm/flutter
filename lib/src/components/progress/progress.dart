import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/spoken.dart';
import '../../base/tells_when_shown.dart';
import '../../base/text_style.dart';
import '../../base/value_track.dart';
import '../../l10n/formats.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

export 'skeleton.dart';
export 'spinner.dart';

/// Shows the progress of a task, for example an upload.
///
/// Give a [value] when the amount of the task is known. With no value, the bar moves in a loop. For content that loads, use a
/// `MonoSkeleton`. For a status with steps, for example an order, use a `MonoTimeline`. For a value that is not a task, use a
/// `MonoMeter`.
///
/// It takes the full width of its parent. In a [Row], put it in an [Expanded]: with no limit of the width, it is only as wide as
/// three targets.
///
/// ```dart
/// MonoProgressBar(label: 'Uploading 3 photos', value: 0.64, resultLabel: 'Uploaded')
/// ```
class MonoProgressBar extends StatefulWidget {
  /// Makes a bar.
  const MonoProgressBar({
    super.key,
    required this.label,
    this.value,
    this.min = 0,
    double? max,
    this.valueText,
    this.resultLabel,
  }) : max = max ?? 1,
       assert(
         // The sum of small parts can be a little more than 1.
         max != null || value == null || value == double.infinity || !(value > 1 + 1e-6),
         'value is more than max. Give max, for example max: 100',
       );

  /// The task, for example "Uploading 3 photos". A screen reader tells it one time when the bar shows.
  final String label;

  /// The amount that is done, from [min] to [max], for example 0.64 for 64 %. Null: the amount is not known.
  ///
  /// Give the maximum only when the system confirms the end of the task.
  final double? value;

  /// The minimum.
  final double min;

  /// The maximum. The default is 1, as in the indicators of Flutter. Give it for a value with a different maximum, for example 100
  /// for a percentage, or the size of a file.
  ///
  /// A value can be larger than the maximum that the app gives, for example when a file becomes smaller. The bar is then at the
  /// maximum. With no maximum, a value above 1 is an error of the app.
  final double max;

  /// The value in words for a screen reader, when it is not a percentage, for example "96 of 240 KB".
  final String? valueText;

  /// The result, for example "Uploaded". A screen reader tells it one time when the value is the maximum.
  final String? resultLabel;

  @override
  State<MonoProgressBar> createState() => _MonoProgressBarState();
}

class _MonoProgressBarState extends State<MonoProgressBar> with TellsWhenShown {
  String? _told;

  /// The part that is done, or null when the amount is not known.
  double? get _part {
    final value = widget.value;
    if (value == null || !value.isFinite) return null;
    if (widget.max <= widget.min) return 0;
    final part = (value - widget.min) / (widget.max - widget.min);
    // Ten times 0.1 is a little less than 1.
    return part > 1 - 1e-11 ? 1 : math.max(0, part);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tell();
  }

  @override
  void didUpdateWidget(MonoProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _tell();
  }

  /// Not each change of the value.
  void _tell() => whenShown(() {
    final text = _part == 1 ? widget.resultLabel ?? widget.label : widget.label;
    if (_told == text) return;
    _told = text;
    announce(context, text);
  });

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ProgressGeometry(mono);
    final part = _part;
    // It rounds down, thus the bar shows 100 % only at the maximum. The small number is for the binary form of a decimal.
    final percent = part == null ? null : (part * 100 + 1e-9).floor();
    final style = textStyleOf(context, MonoTextSize.small);
    return LimitedBox(
      maxWidth: mono.size.targetMin * 3,
      child: Semantics(
        container: true,
        excludeSemantics: true,
        // The role needs a number, thus the value in words is a part of the name.
        role: percent == null ? SemanticsRole.loadingSpinner : SemanticsRole.progressBar,
        label: joinSpoken(context, [widget.label, widget.valueText]),
        value: percent == null ? null : '$percent%',
        minValue: percent == null ? null : '0',
        maxValue: percent == null ? null : '100',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: geometry.labelGap,
          children: [
            Row(
              spacing: geometry.valueGap,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(widget.label, style: style)),
                if (percent != null)
                  Text(
                    MonoFormats.of(context).percent(percent / 100),
                    softWrap: false,
                    style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted, tabular: true),
                  ),
              ],
            ),
            ValueTrack(value: part, height: geometry.trackHeight, jumpsBack: true),
          ],
        ),
      ),
    );
  }
}

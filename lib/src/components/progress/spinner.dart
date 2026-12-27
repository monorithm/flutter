import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/spinner.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';

/// Shows a wait of less than 2 seconds. It shows after 400 ms, thus a quick task shows no spinner.
///
/// For a longer wait, use a `MonoProgressBar`, or a `MonoSkeleton` for content that loads. A `MonoButton` has its own spinner.
class MonoSpinner extends StatefulWidget {
  /// Makes a spinner.
  const MonoSpinner({super.key, required this.label, this.size, this.color});

  /// The activity, for example "Saving". A screen reader tells it one time when the spinner shows.
  final String label;

  /// The size. The default is the icon size of the density.
  final double? size;

  /// The color. The default is the color of the text around the spinner.
  final Color? color;

  @override
  State<MonoSpinner> createState() => _MonoSpinnerState();
}

class _MonoSpinnerState extends State<MonoSpinner> {
  bool _shows = false;

  @override
  void didUpdateWidget(MonoSpinner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_shows && oldWidget.label != widget.label) announce(context, widget.label);
  }

  @override
  Widget build(BuildContext context) {
    final spinner = Spinner(
      size: widget.size,
      color: widget.color,
      stroke: ProgressGeometry(context.mono).spinnerStroke,
      onShown: () {
        setState(() => _shows = true);
        announce(context, widget.label);
      },
    );
    return Semantics(
      container: _shows,
      role: _shows ? SemanticsRole.loadingSpinner : null,
      label: _shows ? widget.label : null,
      child: spinner,
    );
  }
}

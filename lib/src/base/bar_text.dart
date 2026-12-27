import 'package:flutter/widgets.dart';

import 'text_style.dart';

/// Stops the growth of each text in a bar at 130 %: an app bar, a navigation rail, and a sidebar. The bar keeps its size, and
/// no text is cut.
///
/// A surface that opens from the bar, for example a menu, is not a part of it: put [BarText.none] around its content.
class BarText extends StatelessWidget {
  /// Limits the texts in [child].
  const BarText({super.key, required this.child}) : _limits = true;

  /// Gives the full text size of the user to [child], also in a bar.
  const BarText.none({super.key, required this.child}) : _limits = false;

  final bool _limits;

  /// The content.
  final Widget child;

  /// The full text size of the user, also in a bar. Use it for a text that is drawn from a bar but is not a part of it, for
  /// example the name tip of a control.
  static TextScaler fullScalerOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FullText>()?.scaler ?? MediaQuery.textScalerOf(context);

  @override
  Widget build(BuildContext context) {
    final full = context.dependOnInheritedWidgetOfExactType<_FullText>()?.scaler;
    if (!_limits && full == null) return child;
    final now = MediaQuery.textScalerOf(context);
    return _FullText(
      scaler: _limits ? full ?? now : null,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: _limits ? barScalerOf(context) : full),
        child: child,
      ),
    );
  }
}

/// The text size of the user above a bar, or null when there is no limit.
class _FullText extends InheritedWidget {
  const _FullText({required this.scaler, required super.child});

  final TextScaler? scaler;

  @override
  bool updateShouldNotify(_FullText oldWidget) => scaler != oldWidget.scaler;
}

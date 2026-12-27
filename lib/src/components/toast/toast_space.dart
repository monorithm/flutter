import 'package:flutter/widgets.dart';

import '../../app/toast_layer.dart';

/// Tells the toasts that a control of the app is at the bottom edge of the window. Put it around the control, thus a toast shows
/// above it.
///
/// A toast with an action stays until the user closes it. With no space for the control, it can cover the control for all this
/// time. The bars, the sheets, and the dialogs of this package keep their space free without this widget.
///
/// ```dart
/// Scaffold(
///   body: const ProductList(),
///   floatingActionButton: MonoToastSpace(
///     child: FloatingActionButton(onPressed: addProduct, child: const Icon(Icons.add)),
///   ),
/// )
/// ```
///
/// The space goes away together with the control, and also while a full page is in front of it.
class MonoToastSpace extends StatelessWidget {
  /// Keeps the toasts above [child].
  const MonoToastSpace({super.key, required this.child});

  /// The control at the bottom edge, for example a round button in the corner, or a bar with a player.
  final Widget child;

  @override
  Widget build(BuildContext context) => ToastSpace(part: () => _partOf(context), child: child);

  static BottomPart? _partOf(BuildContext context) {
    final box = context.mounted ? context.findRenderObject() : null;
    if (box is! RenderBox || !box.attached || !box.hasSize || box.size.isEmpty) return null;
    return BottomPart(MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size));
  }
}

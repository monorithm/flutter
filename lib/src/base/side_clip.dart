import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';

/// Clips the content of a scroll view at its top and its bottom edge, and some pixels out of its sides. Thus the focus ring
/// and the shadow of a control at the side show fully.
///
/// The scroll view in [child] has [Clip.none]. Use it in a page with a margin of its own.
class SideClip extends StatelessWidget {
  /// Clips [child].
  const SideClip({super.key, this.enabled = true, required this.child});

  /// False clips nothing.
  final bool enabled;

  /// The scroll view.
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    clipper: _SideClipper(context.mono.space.x3),
    clipBehavior: enabled ? Clip.hardEdge : Clip.none,
    child: child,
  );
}

class _SideClipper extends CustomClipper<Rect> {
  const _SideClipper(this.side);

  final double side;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-side, 0, size.width + side, size.height);

  // A list with `flush` asks for the space next to it.
  @override
  Rect getApproximateClipRect(Size size) => getClip(size);

  @override
  bool shouldReclip(_SideClipper oldClipper) => side != oldClipper.side;
}

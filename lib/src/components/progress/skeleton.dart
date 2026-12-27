import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/kept_focus.dart';
import '../../base/skeleton.dart';
import '../../base/text_style.dart';
import '../../tokens/tokens.g.dart';

/// The region of content that the app loads. While it loads, it shows [shapes] with the layout of the real content.
///
/// ```dart
/// MonoSkeleton(
///   label: 'Loading the profile',
///   loading: profile == null,
///   shapes: const Column(spacing: 8, children: [MonoSkeletonShape(widthFactor: 0.5), MonoSkeletonShape()]),
///   child: profile == null ? null : ProfileText(profile),
/// )
/// ```
class MonoSkeleton extends StatefulWidget {
  /// Makes a region.
  const MonoSkeleton({
    super.key,
    required this.label,
    required this.loading,
    required this.shapes,
    this.statusLabel,
    this.resultLabel,
    this.child,
  });

  /// The content that loads, for example "Loading products". A screen reader tells it one time.
  final String label;

  /// True while the app loads the content.
  final bool loading;

  /// The shapes, for example each a [MonoSkeletonShape], in the layout of the real content.
  final Widget shapes;

  /// The text that shows when the load is longer than 5 seconds. The default is [label].
  final String? statusLabel;

  /// The result, for example "24 products". A screen reader tells it one time when the content shows.
  final String? resultLabel;

  /// The content. It shows when [loading] is false.
  final Widget? child;

  @override
  State<MonoSkeleton> createState() => _MonoSkeletonState();
}

class _MonoSkeletonState extends State<MonoSkeleton> {
  @override
  void didUpdateWidget(MonoSkeleton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loading == widget.loading) return;
    if (widget.loading) {
      // A new load removes the content that has the focus.
      keepFocusNear(context);
    } else if (widget.resultLabel case final result?) {
      announce(context, result);
    }
  }

  @override
  Widget build(BuildContext context) => widget.loading
      ? SkeletonRegion(label: widget.label, status: widget.statusLabel, child: widget.shapes)
      : widget.child ?? const SizedBox.shrink();
}

/// One shape of a [MonoSkeleton], with the size of the real part that it replaces.
class MonoSkeletonShape extends StatelessWidget {
  /// A line of text in the text size [size]. With no [width] and no [widthFactor], it fills the width.
  const MonoSkeletonShape({super.key, this.width, this.widthFactor, MonoTextSize this.size = MonoTextSize.body})
    : height = null,
      radius = null;

  /// An image or an avatar. With no [width] or no [height], it fills its parent. [radius] is that of the real image.
  const MonoSkeletonShape.media({super.key, this.width, this.height, required double this.radius})
    : widthFactor = null,
      size = null;

  /// The width.
  final double? width;

  /// The width as a part of the parent, for example 0.5.
  final double? widthFactor;

  /// The height of an image.
  final double? height;

  /// The radius of an image.
  final double? radius;

  /// The text size of a line of text. Null for an image.
  final MonoTextSize? size;

  @override
  Widget build(BuildContext context) {
    final size = this.size;
    final shape = SkeletonShape(
      width: width,
      height: size == null ? height : _lineHeight(context, size),
      radius: radius,
    );
    final factor = widthFactor;
    if (factor == null) return shape;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      heightFactor: 1,
      child: FractionallySizedBox(widthFactor: factor, child: shape),
    );
  }

  static double _lineHeight(BuildContext context, MonoTextSize size) {
    final style = textStyleOf(context, size);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    return scaler.scale(style.fontSize!) * style.height!;
  }
}

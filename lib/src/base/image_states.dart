import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'motion.dart';

/// The state of an image.
enum ImageState {
  /// The image loads.
  loading,

  /// The image shows.
  loaded,

  /// The image did not load.
  failed,
}

/// Loads an image at the size of its box, and tells its state.
///
/// While it loads and after an error, [placeholder] shows. The image fades in, but not when it was already in the memory.
class ImageStates extends StatefulWidget {
  /// Shows [image].
  const ImageStates({
    super.key,
    required this.image,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    required this.placeholder,
    this.onStateChanged,
    this.retryCount = 0,
  });

  /// The image. Null shows the placeholder for the state failed.
  final ImageProvider? image;

  /// The fit in the box.
  final BoxFit fit;

  /// The part of the image that shows when the box cuts it.
  final AlignmentGeometry alignment;

  /// Builds the content for a state other than loaded.
  final Widget Function(BuildContext context, ImageState state) placeholder;

  /// Tells each change of the state.
  final ValueChanged<ImageState>? onStateChanged;

  /// A new number loads the image again after an error.
  final int retryCount;

  @override
  State<ImageStates> createState() => _ImageStatesState();
}

class _ImageStatesState extends State<ImageStates> {
  ImageState _state = ImageState.loading;
  bool _atOnce = false;

  @override
  void initState() {
    super.initState();
    if (widget.image == null) _state = ImageState.failed;
  }

  @override
  void didUpdateWidget(ImageStates oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image == widget.image && oldWidget.retryCount == widget.retryCount) return;
    if (oldWidget.retryCount != widget.retryCount) widget.image?.evict();
    _state = widget.image == null ? ImageState.failed : ImageState.loading;
    _atOnce = false;
  }

  void _set(ImageState state) {
    if (_state == state) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _state == state) return;
      setState(() => _state = state);
      widget.onStateChanged?.call(state);
    });
  }

  @override
  Widget build(BuildContext context) {
    final image = widget.image;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        if (_state != ImageState.loaded) widget.placeholder(context, _state),
        if (image != null)
          Positioned.fill(
            key: ValueKey(widget.retryCount),
            child: LayoutBuilder(
              builder: (context, box) {
                final ratio = MediaQuery.devicePixelRatioOf(context);
                final width = box.maxWidth.isFinite && box.maxWidth > 0 ? (box.maxWidth * ratio).ceil() : null;
                return Image(
                  image: width == null ? image : ResizeImage(image, width: width, policy: ResizeImagePolicy.fit),
                  fit: widget.fit,
                  alignment: widget.alignment,
                  excludeFromSemantics: true,
                  gaplessPlayback: true,
                  frameBuilder: (context, child, frame, wasSynchronous) {
                    if (wasSynchronous) _atOnce = true;
                    if (frame != null) _set(ImageState.loaded);
                    return SmoothOpacity(
                      opacity: frame == null ? 0 : 1,
                      duration: _atOnce ? Duration.zero : context.mono.duration.fast,
                      child: child,
                    );
                  },
                  errorBuilder: (context, error, stack) {
                    _set(ImageState.failed);
                    return const SizedBox.shrink();
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}

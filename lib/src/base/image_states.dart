import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'cover_image.dart';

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
/// While it loads and after an error, [placeholder] shows. The image fades in above it, but not when it was already in the
/// memory. While it loads, a smaller size of the same image that is still in the memory shows in place of [placeholder].
///
/// A larger box loads a larger size, and the old size shows until then. If that load fails, the old size stays. This is also
/// true for a smaller size that a different place showed, for example the card that opened this page.
class ImageStates extends StatefulWidget {
  /// Shows [image].
  const ImageStates({
    super.key,
    required this.image,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.resizes = true,
    this.box,
    this.fades = true,
    required this.placeholder,
    this.onStateChanged,
    this.onError,
    this.retryCount = 0,
  });

  /// The image. Null shows the placeholder for the state failed.
  final ImageProvider? image;

  /// The fit in the box.
  final BoxFit fit;

  /// The part of the image that shows when the box cuts it.
  final AlignmentGeometry alignment;

  /// False decodes the image at its own size. Use it for an image that the app made for this size, for example a thumbnail:
  /// each place that shows it then uses the same one in the memory.
  final bool resizes;

  /// The size that the image needs, for a box that changes its size in a motion. The default is the size of the box.
  final Size? box;

  /// False shows the image as soon as its data comes.
  final bool fades;

  /// Builds the content for a state other than loaded.
  final Widget Function(BuildContext context, ImageState state) placeholder;

  /// Tells each change of the state, after the frame. A new image and a new [retryCount] change it to loading.
  final ValueChanged<ImageState>? onStateChanged;

  /// Tells why the image did not load, after [onStateChanged].
  final void Function(Object error, StackTrace? stackTrace)? onError;

  /// A new number loads the image again after an error.
  final int retryCount;

  @override
  State<ImageStates> createState() => _ImageStatesState();
}

class _ImageStatesState extends State<ImageStates> with SingleTickerProviderStateMixin {
  /// A box that grows by some pixels does not load the image again: the sizes have steps.
  static const int _step = 64;

  late final AnimationController _fade;
  ImageState _state = ImageState.loading;
  ImageState? _next;

  /// The size that loads now, and the last size that showed.
  CoverImage? _wanted;
  CoverImage? _good;

  /// A size of a different place, for example of the card that opened this page.
  CoverImage? _early;

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve)
      ..addStatusListener((status) {
        // The placeholder goes away below the image that shows fully.
        if (status == AnimationStatus.completed) setState(() {});
      });
    if (widget.image == null) _state = ImageState.failed;
  }

  @override
  void didUpdateWidget(ImageStates oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image == widget.image && oldWidget.retryCount == widget.retryCount) return;
    final before = _state;
    final now = widget.image == null ? ImageState.failed : ImageState.loading;
    _state = now;
    _next = null;
    _wanted = _good = _early = null;
    _fade.value = 0;
    if (now == before) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _state == now) widget.onStateChanged?.call(now);
    });
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  void _set(ImageState state, {bool atOnce = false, VoidCallback? then}) {
    if (_next == state) return;
    _next = state;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _next != state || _state == state) return;
      setState(() => _state = state);
      if (state == ImageState.loaded) {
        if (atOnce) {
          _fade.value = 1;
        } else {
          _fade
            ..duration = context.mono.duration.fast
            ..forward(from: 0);
        }
      }
      widget.onStateChanged?.call(state);
      then?.call();
    });
  }

  void _fail(ImageProvider image, Object error, StackTrace? stackTrace) {
    final configuration = createLocalImageConfiguration(context);
    _set(
      ImageState.failed,
      then: () {
        // An image that failed can stay in the memory. Then the next load fails at once, with no request.
        if (image is! CoverImage) {
          image
              .obtainKey(configuration)
              .then<void>((key) => PaintingBinding.instance.imageCache.evict(key), onError: (_) {});
        }
        widget.onError?.call(error, stackTrace);
      },
    );
  }

  ImageProvider _sized(BuildContext context, ImageProvider image, Size box) {
    // The app selected the size.
    if (!widget.resizes || image is ResizeImage) return image;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    int pixels(double side, int before) {
      if (!side.isFinite || side <= 0) return before;
      final exact = side * ratio;
      if (exact <= before) return before;
      // While a window grows, the image loads only some times.
      return (math.max(exact, before * 1.5) / _step).ceil() * _step;
    }

    final now = _wanted;
    final (width, height) = (pixels(box.width, now?.width ?? 0), pixels(box.height, now?.height ?? 0));
    if (width == 0 || height == 0) return image;
    if (now == null) {
      final early = CoverImage.inMemory(image, createLocalImageConfiguration(context));
      _early = early;
    }
    return _wanted = CoverImage(image, width: width, height: height, cover: widget.fit != BoxFit.contain);
  }

  Widget _picture(ImageProvider image, {ImageFrameBuilder? frame, ImageErrorWidgetBuilder? error}) => Image(
    image: image,
    fit: widget.fit,
    alignment: widget.alignment,
    excludeFromSemantics: true,
    gaplessPlayback: true,
    frameBuilder: frame,
    errorBuilder: error ?? (context, error, stack) => const SizedBox.shrink(),
  );

  Widget _image(BuildContext context, ImageProvider image) => _picture(
    image,
    frame: (context, child, frame, wasSynchronous) {
      if (frame != null) {
        if (image is CoverImage) {
          _good = image;
          image.remember();
        }
        _set(ImageState.loaded, atOnce: wasSynchronous || !widget.fades);
      }
      if (_state != ImageState.loaded && frame != null && (wasSynchronous || !widget.fades)) return child;
      return FadeTransition(opacity: _fade, child: child);
    },
    error: (context, error, stackTrace) {
      final small = _good ?? _early;
      if (small == null || small == image) {
        _fail(image, error, stackTrace);
        return const SizedBox.shrink();
      }
      _set(ImageState.loaded, atOnce: true);
      return _picture(small);
    },
  );

  @override
  Widget build(BuildContext context) {
    final image = widget.image;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        if (_state != ImageState.loaded || !_fade.isCompleted) widget.placeholder(context, _state),
        if (image != null)
          Positioned.fill(
            key: ValueKey((image, widget.retryCount)),
            child: LayoutBuilder(
              builder: (context, box) {
                final sized = _sized(context, image, widget.box ?? box.biggest);
                final early = _early;
                final shows = _image(context, sized);
                if (early == null || early == sized) return shows;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_state != ImageState.loaded || !_fade.isCompleted) _picture(early),
                    KeyedSubtree(key: const ValueKey('sharp'), child: shows),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

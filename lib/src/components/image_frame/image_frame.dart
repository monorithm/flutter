import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../app/shared_photo.dart';
import '../../base/focus_ring.dart';
import '../../base/image_states.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/skeleton.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'image_frame_message.dart';

/// The ratio of a [MonoImageFrame].
enum MonoImageFrameRatio {
  /// 1 : 1.
  square(1),

  /// 4 : 5.
  portrait(4 / 5),

  /// 9 : 16.
  story(9 / 16),

  /// 16 : 9.
  wide(16 / 9);

  const MonoImageFrameRatio(this.value);

  /// The width divided by the height.
  final double value;
}

/// The corners of a [MonoImageFrame].
enum MonoImageFrameRadius {
  /// The large radius, for a card.
  lg,

  /// The medium radius, for a thumbnail.
  md,

  /// No radius, for the full-screen feed.
  none,
}

/// One image at a fixed ratio. The frame has its full size in each state, thus the layout does not move.
///
/// ```dart
/// MonoImageFrame(image: NetworkImage(photo.url), alt: 'A blue bag', heroTag: photo.id)
/// ```
///
/// - The image fills the frame, and the frame cuts the part that is outside. It decodes at the size of the frame.
/// - While it loads, [thumbnail] shows, or the shape of a skeleton. After an error, the frame shows the action Try again.
/// - A `ListView.builder` or a `GridView.builder` makes only the frames near the screen, thus only their images load. In a
///   [Column], each image loads at once.
/// - It has the full width of its parent. In a parent that also gives the height, for example a cell of a [GridView], it keeps its
///   ratio and is at the center: give the cell the same ratio, for example `childAspectRatio:
///   MonoImageFrameRatio.portrait.value`.
class MonoImageFrame extends StatefulWidget {
  /// Shows [image].
  const MonoImageFrame({
    super.key,
    required this.image,
    required this.alt,
    this.sizes,
    this.thumbnail,
    this.ratio = MonoImageFrameRatio.portrait,
    this.radius = MonoImageFrameRadius.lg,
    this.first = false,
    this.processing = false,
    this.heroTag,
    this.processingLabel,
    this.failedLabel,
    this.retryLabel,
    this.onLoad,
    this.onError,
    this.onRetry,
    this.child,
  });

  /// The image. With no image, the frame stays in the loading state.
  final ImageProvider? image;

  /// The name of the image in each state. Give an empty text only for a decoration.
  final String alt;

  /// The same image in more sizes: the width in pixels, and the image. The frame loads the smallest one that fills it, and
  /// not [image].
  final Map<int, ImageProvider>? sizes;

  /// A small image that shows until the image is there.
  final ImageProvider? thumbnail;

  /// The ratio of the frame.
  final MonoImageFrameRatio ratio;

  /// The corners of the frame.
  final MonoImageFrameRadius radius;

  /// True for the first image of a page. With no [thumbnail], it shows as soon as its data comes, with no fade.
  final bool first;

  /// True after an upload, until the image is ready. An image that failed before then loads again.
  final bool processing;

  /// The identity of a photo that is on a card and on the page that the card opens, for example the id of the item. Give the
  /// two frames the same value: the photo then moves from the one place to the other, also with a back gesture. It must be
  /// different for each photo of a page. With reduced motion, the photo does not move.
  final Object? heroTag;

  /// The text while [processing] is true. The default is "Processing".
  final String? processingLabel;

  /// The text of an image that cannot load. The default is "Cannot show the image".
  final String? failedLabel;

  /// The action that loads the image again. The default is "Try again".
  final String? retryLabel;

  /// Called one time for each image, when it is loaded.
  final VoidCallback? onLoad;

  /// Called when the image cannot load. Try again is a new load.
  final VoidCallback? onError;

  /// Called at Try again, before the image loads again.
  final VoidCallback? onRetry;

  /// Content on the image, for example a counter in an [Align]. It fills the frame. The message of an image that cannot load is
  /// above it.
  final Widget? child;

  @override
  State<MonoImageFrame> createState() => _MonoImageFrameState();
}

class _MonoImageFrameState extends State<MonoImageFrame> with FocusRingState {
  /// It holds the focus while the action is not there. The Tab key does not stop on it.
  final FocusNode _frame = FocusNode(debugLabel: 'MonoImageFrame', skipTraversal: true);
  final FocusNode _action = FocusNode(debugLabel: 'MonoImageFrame, the action');

  ImageState _state = ImageState.loading;
  int _attempt = 0;

  /// The selected width of [MonoImageFrame.sizes], and the last one that showed.
  int? _width;
  int? _good;

  /// The width that did not load, while a smaller one shows.
  int? _bad;

  /// True after [MonoImageFrame.onLoad] for this image.
  bool _isTold = false;

  bool get _hasImage => widget.image != null || (widget.sizes?.isNotEmpty ?? false);

  @override
  void didUpdateWidget(MonoImageFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isNew = oldWidget.image != widget.image || !_sameSizes(oldWidget.sizes, widget.sizes);
    if (!isNew && oldWidget.processing == widget.processing) return;
    if (isNew) _isTold = false;
    _holdFocus();
    _load();
    _width = _good = _bad = null;
  }

  /// The action goes away, thus the frame holds the focus.
  void _holdFocus() {
    if (_action.hasFocus) _frame.requestFocus();
  }

  static bool _sameSizes(Map<int, ImageProvider>? a, Map<int, ImageProvider>? b) =>
      a?.length == b?.length && (a == null || a.entries.every((entry) => b![entry.key] == entry.value));

  @override
  void dispose() {
    _frame.dispose();
    _action.dispose();
    super.dispose();
  }

  void _load() {
    _attempt++;
    _state = ImageState.loading;
  }

  void _retry() {
    widget.onRetry?.call();
    if (!mounted) return;
    _holdFocus();
    setState(_load);
  }

  /// The photo in a motion between two pages is a second image of this frame. It tells the same states.
  void _onState(int attempt, ImageState state) {
    // In a motion between two pages, the second image can still be the one of an older attempt.
    if (!mounted || attempt != _attempt) return;
    if (state == ImageState.loaded) {
      final good = _width ?? 0;
      if (_good == good) return;
      setState(() {
        _state = state;
        _good = good;
      });
      if (_isTold) return;
      _isTold = true;
      widget.onLoad?.call();
      return;
    }
    if (state != ImageState.failed || _state == state) return;
    if (_good != null && _width != null && _width != _good) {
      // A larger size did not load. The one before it stays.
      setState(() {
        _bad = _width;
        _width = _good;
      });
      return;
    }
    setState(() => _state = state);
    widget.onError?.call();
    if (_frame.hasPrimaryFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _frame.hasPrimaryFocus) _action.requestFocus();
      });
    }
  }

  /// The smallest size that fills [pixels]. The frame does not go back to a smaller one.
  ImageProvider? _source(double pixels) {
    final sizes = widget.sizes;
    if (sizes == null || sizes.isEmpty) return widget.image;
    final widths = sizes.keys.toList()..sort();
    final fits = widths.firstWhere((width) => width >= pixels, orElse: () => widths.last);
    final now = _width;
    if (now == null || (fits > now && fits != _bad && _state != ImageState.failed && _good == now)) _width = fits;
    return sizes[_width];
  }

  Widget _photo(BuildContext context, Size size, BorderRadius corners) {
    final fades = !reducedMotionOf(context);
    final source = _source(size.width * MediaQuery.devicePixelRatioOf(context));
    // The size before it is a good thumbnail.
    final sizes = widget.sizes;
    final before = sizes != null && _good != _width ? sizes[_good] : null;
    final small = before ?? widget.thumbnail;
    final shape = SkeletonRegion(
      label: '',
      child: SkeletonShape(radius: corners.topLeft.x),
    );
    final attempt = _attempt;
    final wait = small == null
        ? shape
        : ImageStates(image: small, resizes: false, fades: false, placeholder: (context, state) => shape);
    if (source == null) return wait;
    return ImageStates(
      key: ValueKey(attempt),
      image: source,
      // The app made each of its sizes for a width.
      resizes: sizes == null,
      box: size,
      fades: fades && !(widget.first && small == null),
      onStateChanged: (state) => _onState(attempt, state),
      placeholder: (context, state) => wait,
    );
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final words = MonoLocalizations.of(context);
    final corners = BorderRadius.circular(switch (widget.radius) {
      MonoImageFrameRadius.lg => mono.radius.lg,
      MonoImageFrameRadius.md => mono.radius.md,
      MonoImageFrameRadius.none => 0,
    });
    final tag = widget.heroTag;
    final child = widget.child;
    // The Align gives the frame its ratio in a parent that gives the width and the height.
    final frame = Align(
      widthFactor: 1,
      heightFactor: 1,
      child: AspectRatio(
        aspectRatio: widget.ratio.value,
        child: _NoOwnSize(
          child: Focus(
            focusNode: _frame,
            includeSemantics: false,
            onFocusChange: (_) => focusChanged(_frame.hasPrimaryFocus),
            child: FocusRing(
              show: showsRing,
              radius: corners.topLeft.x,
              child: ClipRRect(
                borderRadius: corners,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: mono.color.raised,
                    borderRadius: corners,
                    border: Border.all(color: mono.color.lineSubtle, width: ImageFrameGeometry(mono).ring),
                  ),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final size = box.biggest;
                      Widget content;
                      if (widget.processing) {
                        content = ProcessingMessage(
                          text: widget.processingLabel ?? words.imageFrameProcessing,
                          frame: size,
                        );
                      } else if (_state == ImageState.failed && _hasImage) {
                        content = FailedMessage(
                          text: widget.failedLabel ?? words.imageFrameFailed,
                          action: widget.retryLabel ?? words.imageFrameRetry,
                          onRetry: _retry,
                          focusNode: _action,
                          frame: size,
                        );
                      } else {
                        content = _photo(context, size, corners);
                        if (tag != null) content = SharedPhoto(tag: tag, corners: corners, child: content);
                      }
                      final isFailed = content is FailedMessage;
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          if (!isFailed) KeyedSubtree(key: const ValueKey('photo'), child: content),
                          if (child != null) KeyedSubtree(key: const ValueKey('child'), child: child),
                          // A shade on the image must not get the press on Try again.
                          if (isFailed) content,
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (widget.alt.isEmpty) return frame;
    return Semantics(container: true, explicitChildNodes: true, image: true, label: widget.alt, child: frame);
  }
}

/// Tells a parent that asks for the size of the content that the frame has none. A `LayoutBuilder` cannot answer this.
class _NoOwnSize extends SingleChildRenderObjectWidget {
  const _NoOwnSize({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderNoOwnSize();
}

class _RenderNoOwnSize extends RenderProxyBox {
  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;

  @override
  double computeMinIntrinsicHeight(double width) => 0;

  @override
  double computeMaxIntrinsicHeight(double width) => 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.smallest;

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) => null;
}

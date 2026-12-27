import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/group_name.dart';
import '../../base/last_input.dart';
import '../../base/media_button.dart';
import '../../base/over_margin.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../image_frame/image_frame.dart';
import 'gallery_model.dart';
import 'gallery_parts.dart';
import 'gallery_viewer.dart';
import 'photo_track.dart';

export 'gallery_model.dart' show MonoGalleryPhoto;

/// The photos of one item. A press on the photo shows it on the full screen, with a zoom.
///
/// ```dart
/// MonoGallery(
///   title: 'Travel bag',
///   photos: [
///     for (final photo in item.photos)
///       MonoGalleryPhoto(image: NetworkImage(photo.url), thumbnail: NetworkImage(photo.small), alt: photo.text),
///   ],
/// )
/// ```
///
/// - In a window of 768 px or more, the thumbnails are at the start side, and the photo has round corners.
/// - In a narrower window, the photo has square corners. In a `MonoPageBody`, a gallery with the full width of the content goes
///   over the margin to the two edges of the page. In a page of a different kind, put the gallery there with no space at its
///   sides. Dots show below the photo for six photos or less.
/// - A swipe, the arrows, the arrow keys, and the thumbnails show a different photo.
/// - A photo loads when it is next to the photo that shows. The first ones do not wait for the other ones.
///
/// In a wide window, a photo with the full width of a page is higher than the window. Thus put the gallery and the text of the
/// item next to each other there:
///
/// ```dart
/// switch (MonoWindow.of(context).layout) {
///   MonoLayout.phone => Column(children: [gallery, text]),
///   _ => Row(
///     crossAxisAlignment: CrossAxisAlignment.start,
///     spacing: context.mono.space.x6,
///     children: [Expanded(child: gallery), Expanded(child: text)],
///   ),
/// }
/// ```
class MonoGallery extends StatefulWidget {
  /// Shows [photos].
  const MonoGallery({
    super.key,
    required this.title,
    required this.photos,
    this.ratio = MonoImageFrameRatio.portrait,
    this.index,
    this.initialIndex = 0,
    this.onIndexChanged,
    this.first = false,
  });

  /// The name of the item in the photos, for example "Travel bag".
  final String title;

  /// The photos. The first one is the cover.
  final List<MonoGalleryPhoto> photos;

  /// The ratio of each photo in the gallery. The viewer shows the complete photo.
  final MonoImageFrameRatio ratio;

  /// The photo that shows, from 0. With no index, the gallery keeps it.
  final int? index;

  /// The photo that shows first, when [index] is null.
  final int initialIndex;

  /// Called when the user goes to a different photo.
  final ValueChanged<int>? onIndexChanged;

  /// True for the first gallery of a page. Its first photo shows as soon as its data comes.
  final bool first;

  @override
  State<MonoGallery> createState() => _MonoGalleryState();
}

/// More photos have the counter only.
const int _maxDots = 6;

class _MonoGalleryState extends State<MonoGallery> with FocusRingState {
  late final GalleryModel _model = GalleryModel(widget.initialIndex);
  final GlobalKey<PhotoThumbnailsState> _thumbnails = GlobalKey();
  final GlobalKey _frame = GlobalKey();
  final FocusNode _row = FocusNode(debugLabel: 'photos');
  final FocusNode _expand = FocusNode(debugLabel: 'open the viewer');
  bool _hovered = false;
  bool _isWide = false;

  /// The photo that shows is there, thus the ones next to it can load.
  bool _loadsNear = false;
  bool _isOpen = false;

  @override
  void initState() {
    super.initState();
    _update();
    _model.addListener(_onModel);
    _row.addListener(() => focusChanged(_row.hasPrimaryFocus));
  }

  void _update() => _model.update(widget.title, widget.photos, widget.index, widget.onIndexChanged);

  void _onModel() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(MonoGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hadFocus = _thumbnails.currentState?.hasFocus ?? false;
    _update();
    // The app can remove the photo of the thumbnail that has the focus.
    if (hadFocus) _keepFocus();
  }

  void _keepFocus() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final column = _thumbnails.currentState;
    column != null ? column.focusCurrent() : (_model.count > 1 ? _row : _expand).requestFocus();
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isWide = MediaQuery.sizeOf(context).width >= GalleryGeometry(context.mono).narrowBelowWidth;
    if (_isWide && !isWide && (_thumbnails.currentState?.hasFocus ?? false)) _keepFocus();
    _isWide = isWide;
  }

  @override
  void dispose() {
    // An open viewer keeps the model.
    _model.removeListener(_onModel);
    _row.dispose();
    _expand.dispose();
    super.dispose();
  }

  void _select(int to) {
    final text = _model.select(context, to);
    if (text != null && mounted) announce(context, text);
  }

  Future<void> _open([Offset? tap]) async {
    if (_isOpen || _model.count == 0) return;
    _isOpen = true;
    // At the close, the focus goes back to the action that opens the viewer.
    _expand.requestFocus();
    final size = _frame.currentContext?.size ?? Size.zero;
    // During the exit, a press goes through the viewer to the photo. It does not open the viewer again.
    await showGalleryViewer(context, _model, shown: size.width * MediaQuery.devicePixelRatioOf(context), tap: tap);
    _isOpen = false;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final inColumn = _thumbnails.currentState?.hasFocus ?? false;
    final way = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight => way,
      LogicalKeyboardKey.arrowLeft => -way,
      LogicalKeyboardKey.arrowDown when inColumn => 1,
      LogicalKeyboardKey.arrowUp when inColumn => -1,
      _ => 0,
    };
    if (step == 0) return KeyEventResult.ignored;
    _select(_model.index + step);
    // The focus moves with the photo.
    if (inColumn) _keepFocus();
    return KeyEventResult.handled;
  }

  void _loaded() {
    if (_loadsNear) return;
    // The frame can tell it during a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _loadsNear = true);
    });
  }

  Widget _photo(BuildContext context, int i) {
    final words = MonoLocalizations.of(context);
    final photo = _model.photos[i];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.listItem,
      child: MonoImageFrame(
        key: ValueKey(photo.id),
        image: photo.image,
        sizes: photo.sizes,
        thumbnail: photo.thumbnail,
        alt: _model.altOf(context, i),
        ratio: widget.ratio,
        radius: MonoImageFrameRadius.none,
        first: widget.first && i == 0,
        heroTag: i == _model.index ? photo.heroTag : null,
        failedLabel: words.galleryFailed,
        retryLabel: words.galleryRetry,
        onLoad: _loaded,
        onError: (_, _) => _loaded(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = GalleryGeometry(mono);
    final words = MonoLocalizations.of(context);
    final model = _model;
    final (:count, :index) = (count: model.count, index: model.index);
    final hasMore = count > 1;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final radius = _isWide ? mono.radius.lg : 0.0;
    final inset = geometry.controlInset;
    void swipe(int to) => model.swipe(context, to);

    final track = Focus(
      focusNode: _row,
      canRequestFocus: hasMore,
      includeSemantics: false,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        role: SemanticsRole.list,
        // On a phone, a row with no text is no stop. It gets the focus only from a keyboard.
        focusable: hasMore && (isFocused || !stopsAtGroups),
        focused: hasMore && (isFocused || !stopsAtGroups) ? isFocused : null,
        // A photo with no text of its own has its position in its name. The list with the focus also tells it.
        value: hasMore && (isFocused || model.photos[index].alt != null) ? model.positionOf(context, index) : null,
        onScrollLeft: hasMore ? () => swipe(index + (isRtl ? -1 : 1)) : null,
        onScrollRight: hasMore ? () => swipe(index + (isRtl ? 1 : -1)) : null,
        child: MouseRegion(
          cursor: SystemMouseCursors.zoomIn,
          child: GestureDetector(
            excludeFromSemantics: true,
            onTapUp: (details) => unawaited(_open(details.globalPosition)),
            child: PhotoTrack(index: index, count: count, loadsNear: _loadsNear, onSwipe: swipe, itemBuilder: _photo),
          ),
        ),
      ),
    );
    final frame = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: ClipRRect(
        key: _frame,
        borderRadius: BorderRadius.circular(radius),
        child: AspectRatio(
          aspectRatio: widget.ratio.value,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (count == 0) ColoredBox(color: mono.color.raised) else track,
              for (final isNext in const [false, true])
                if (hasMore) GalleryArrow(model: model, isNext: isNext, visible: _hovered, onGo: _select),
              if (count > 0)
                // In a narrow window, a press on the photo opens the viewer. The action shows only when it has the focus, and
                // the counter is in the other corner.
                PositionedDirectional(
                  top: inset,
                  start: _isWide ? null : inset,
                  end: _isWide ? inset : null,
                  child: OnPhoto(
                    visible: _isWide,
                    child: MediaButton(
                      source: 'gallery',
                      label: words.galleryExpand,
                      focusNode: _expand,
                      size: math.max(geometry.controlSize, mono.size.targetMin),
                      iconSize: geometry.expandIcon,
                      onPressed: () => unawaited(_open()),
                      icon: const MonoIcon(MonoIcons.fullscreen),
                    ),
                  ),
                ),
              if (hasMore)
                PositionedDirectional(
                  top: _isWide ? null : inset,
                  bottom: _isWide ? inset : null,
                  end: inset,
                  child: PhotoCounter(text: model.counter(context)),
                ),
              PhotoRing(show: showsRing, radius: radius),
            ],
          ),
        ),
      ),
    );
    final start = geometry.thumbnailWidth + geometry.photoGap;
    final room = mono.space.x1;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.title,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: geometry.dotsGap,
          children: [
            OverMargin(
              enabled: !_isWide,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (hasMore && _isWide)
                    // The column is not higher than the photo. It cuts its content, thus the rings have some space.
                    PositionedDirectional(
                      top: -room,
                      bottom: -room,
                      start: -room,
                      width: geometry.thumbnailWidth + 2 * room,
                      child: PhotoThumbnails(
                        key: _thumbnails,
                        model: model,
                        ratio: widget.ratio.value,
                        onSelect: _select,
                      ),
                    ),
                  Padding(
                    padding: EdgeInsetsDirectional.only(start: hasMore && _isWide ? start : 0),
                    child: frame,
                  ),
                ],
              ),
            ),
            if (hasMore && !_isWide && count <= _maxDots) PhotoDots(count: count, index: index),
          ],
        ),
      ),
    );
  }
}

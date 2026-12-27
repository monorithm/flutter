import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/focus_ring.dart';
import '../../base/image_states.dart';
import '../../base/last_input.dart';
import '../../base/media_button.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'gallery_model.dart';

/// A control on the photo. It shows while the pointer is on the photo, and while it has the focus of the keyboard.
///
/// A control that does not show takes no press: the press goes to the photo. A screen reader can always use it.
class OnPhoto extends StatefulWidget {
  /// Shows [child] while [visible] is true.
  const OnPhoto({super.key, required this.visible, required this.child});

  /// True shows the control also with no focus.
  final bool visible;

  /// The control.
  final Widget child;

  @override
  State<OnPhoto> createState() => _OnPhotoState();
}

class _OnPhotoState extends State<OnPhoto> with FocusRingState {
  @override
  Widget build(BuildContext context) {
    final shows = widget.visible || showsRing;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: focusChanged,
      child: _TakesPress(
        takes: shows,
        child: Smooth<double>(
          value: shows ? 1 : 0,
          lerp: (a, b, t) => a! + (b! - a) * t,
          builder: (context, value, child) =>
              Opacity(opacity: value.clamp(0, 1), alwaysIncludeSemantics: true, child: child),
          child: widget.child,
        ),
      ),
    );
  }
}

class _TakesPress extends SingleChildRenderObjectWidget {
  const _TakesPress({required this.takes, super.child});

  final bool takes;

  @override
  _RenderTakesPress createRenderObject(BuildContext context) => _RenderTakesPress(takes);

  @override
  void updateRenderObject(BuildContext context, _RenderTakesPress renderObject) => renderObject.takes = takes;
}

/// `IgnorePointer` also takes the actions of a screen reader away.
class _RenderTakesPress extends RenderProxyBox {
  _RenderTakesPress(this.takes);

  bool takes;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      takes && super.hitTest(result, position: position);
}

/// One of the two arrows, at its place on the photo.
class GalleryArrow extends StatelessWidget {
  /// Makes the arrow to the next photo, or to the previous one.
  const GalleryArrow({
    super.key,
    required this.model,
    required this.isNext,
    required this.visible,
    required this.onGo,
    this.inset = 0,
  });

  /// The photos.
  final GalleryModel model;

  /// True for the arrow to the next photo.
  final bool isNext;

  /// True while the pointer is on the photo.
  final bool visible;

  /// Goes to a photo.
  final ValueChanged<int> onGo;

  /// The space of the camera and of the round corners at this side.
  final double inset;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = GalleryGeometry(mono);
    final words = MonoLocalizations.of(context);
    final to = model.index + (isNext ? 1 : -1);
    final place = geometry.controlInset + inset;
    return Positioned.directional(
      textDirection: Directionality.of(context),
      start: isNext ? null : place,
      end: isNext ? place : null,
      top: 0,
      bottom: 0,
      child: Center(
        child: OnPhoto(
          visible: visible,
          child: MediaButton(
            source: 'gallery',
            label: isNext ? words.galleryNext : words.galleryPrevious,
            size: math.max(geometry.controlSize, mono.size.targetMin),
            iconSize: geometry.controlIcon,
            onPressed: to < 0 || to >= model.count ? null : () => onGo(to),
            // The set has one arrow head. It has a mirror in a right-to-left layout.
            icon: isNext
                ? const MonoIcon(MonoIcons.chevronRight)
                : const RotatedBox(quarterTurns: 2, child: MonoIcon(MonoIcons.chevronRight)),
          ),
        ),
      ),
    );
  }
}

/// The ring of the row of the photos. It is in the photo, white with a dark gap, thus it shows on each photo.
class PhotoRing extends StatelessWidget {
  /// Shows the ring while [show] is true.
  const PhotoRing({super.key, required this.show, this.radius = 0});

  /// True while the row has the focus of the keyboard.
  final bool show;

  /// The radius of the frame.
  final double radius;

  @override
  Widget build(BuildContext context) {
    final focus = context.mono.focus;
    final inset = focus.ringWidth + 2 * focus.ringOffset;
    return IgnorePointer(
      child: Padding(
        padding: EdgeInsets.all(inset),
        child: FocusRing(
          show: show,
          form: FocusRingForm.media,
          radius: math.max(0, radius - inset),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// The counter on the photo.
class PhotoCounter extends StatelessWidget {
  /// Shows [text], for example "2 / 6".
  const PhotoCounter({super.key, required this.text});

  /// The counter.
  final String text;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = GalleryGeometry(mono);
    return ExcludeSemantics(
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: mono.color.mediaScrim,
            borderRadius: BorderRadius.circular(mono.radius.full),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: geometry.counterHeight),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: geometry.counterPadding),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  text,
                  maxLines: 1,
                  softWrap: false,
                  style: textStyleOf(
                    context,
                    MonoTextSize.micro,
                    color: mono.color.mediaFg,
                    weight: mono.fontWeight.strong,
                    tabular: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One dot for each photo. A screen reader hears the position, thus the dots are a decoration.
class PhotoDots extends StatelessWidget {
  /// Shows [count] dots.
  const PhotoDots({super.key, required this.count, required this.index});

  /// The number of photos.
  final int count;

  /// The photo that shows.
  final int index;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = GalleryGeometry(mono);
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: geometry.dotGap,
        children: [
          for (var i = 0; i < count; i++)
            Smooth<double>(
              value: i == index ? geometry.dotCurrentWidth : geometry.dotSize,
              lerp: (a, b, t) => a! + (b! - a) * t,
              duration: reducedMotionOf(context) ? Duration.zero : mono.duration.slide,
              curve: mono.easing.easeOut,
              builder: (context, width, child) => SizedBox(width: width, height: geometry.dotSize, child: child),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: i == index ? mono.color.fgStrong : mono.color.fgFaint,
                  borderRadius: BorderRadius.circular(mono.radius.full),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The small photos in a column. The column is one stop of the Tab key, and it scrolls when it is higher than the photo.
class PhotoThumbnails extends StatefulWidget {
  /// Shows the small photos of [model].
  const PhotoThumbnails({super.key, required this.model, required this.ratio, required this.onSelect});

  /// The photos.
  final GalleryModel model;

  /// The width divided by the height.
  final double ratio;

  /// Selects a photo.
  final ValueChanged<int> onSelect;

  @override
  State<PhotoThumbnails> createState() => PhotoThumbnailsState();
}

/// Moves the focus in the column.
class PhotoThumbnailsState extends State<PhotoThumbnails> {
  final ScrollController _scroll = ScrollController();
  late final _ColumnNode _column = _ColumnNode(() => _nodes[widget.model.index]?.parent != null);
  final Map<int, FocusNode> _nodes = {};
  int _shown = -1;

  @override
  void initState() {
    super.initState();
    _column.addListener(() {
      if (_column.hasPrimaryFocus) focusCurrent();
    });
  }

  /// True while the column or a thumbnail has the focus.
  bool get hasFocus => _column.hasFocus;

  /// Gives the focus to the thumbnail of the photo that shows, also when the user scrolled it out of view.
  void focusCurrent() {
    _show();
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) _nodes[widget.model.index]?.requestFocus();
      })
      ..ensureVisualUpdate();
  }

  double _extent(BuildContext context) {
    final mono = context.mono;
    final geometry = GalleryGeometry(mono);
    return math.max(geometry.thumbnailWidth / widget.ratio, mono.size.targetMin) + geometry.thumbnailGap;
  }

  /// The thumbnail of the photo comes into view in its column. The page does not scroll.
  void _show() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final gap = GalleryGeometry(context.mono).thumbnailGap;
    final position = _scroll.position;
    final extent = _extent(context);
    final height = extent - gap;
    final top = widget.model.index * extent;
    final view = position.viewportDimension - 2 * context.mono.space.x1;
    if (top < position.pixels) {
      _scroll.jumpTo(math.max(0, top - height / 2));
    } else if (top + height > position.pixels + view) {
      _scroll.jumpTo(math.min(position.maxScrollExtent, top + height - view + height / 2));
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    for (final node in _nodes.values) {
      node.dispose();
    }
    _column.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = GalleryGeometry(mono);
    final model = widget.model;
    // In a page below a different page, the column can have no layout. It shows the thumbnail when the page comes.
    if (_shown != model.index && TickerMode.valuesOf(context).enabled) {
      _shown = model.index;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _show();
      });
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      // The usual widget writes its own values to the node.
      child: Focus.withExternalFocusNode(
        focusNode: _column,
        includeSemantics: false,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false, overscroll: false),
          child: ListView.builder(
            controller: _scroll,
            primary: false,
            // The rings of the thumbnails stay in view.
            padding: EdgeInsets.all(mono.space.x1),
            itemExtent: _extent(context),
            itemCount: model.count,
            itemBuilder: (context, i) {
              final photo = model.photos[i];
              final isCurrent = i == model.index;
              final small = photo.thumbnail ?? photo.source(0);
              final node = _nodes[i] ??= _ThumbnailNode(_column, 'thumbnail $i');
              return _WhileFocused(
                node: node,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Pressable(
                    source: 'gallery',
                    label: model.positionOf(context, i),
                    selected: isCurrent,
                    moment: null,
                    focusNode: node,
                    skipTraversal: !isCurrent,
                    onPressed: () => widget.onSelect(i),
                    builder: (context, state) => FocusRing(
                      show: state.ring,
                      radius: mono.radius.md,
                      child: SizedBox(
                        width: geometry.thumbnailWidth,
                        height: geometry.thumbnailWidth / widget.ratio,
                        child: DecoratedBox(
                          position: DecorationPosition.foreground,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(mono.radius.md),
                            border: isCurrent
                                ? Border.all(
                                    color: color.fgStrong,
                                    width: geometry.thumbnailSelectedRing,
                                    strokeAlign: BorderSide.strokeAlignOutside,
                                  )
                                : Border.all(color: color.lineSubtle, width: geometry.thumbnailRing),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(mono.radius.md),
                            child: ColoredBox(
                              color: color.raised,
                              // A small photo that did not load shows nothing. The photo has the message.
                              child: ImageStates(
                                image: small,
                                resizes: photo.thumbnail == null && photo.sizes == null,
                                fades: !reducedMotionOf(context),
                                placeholder: (context, state) => const SizedBox.expand(),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The stop of the Tab key while the thumbnail of the photo is not in the tree: the user scrolled the column, and a list has
/// only the items near its view. The column then gives the focus to the thumbnail.
class _ColumnNode extends FocusNode {
  _ColumnNode(this._hasCurrent) : super(debugLabel: 'thumbnails');

  final bool Function() _hasCurrent;

  @override
  bool get skipTraversal => super.skipTraversal || _hasCurrent();
}

/// The focus of a thumbnail. A thumbnail that is out of view has no place on the screen. For the sequence of the Tab key, it
/// has the place of its column.
class _ThumbnailNode extends FocusNode {
  _ThumbnailNode(this._column, String name) : super(debugLabel: name);

  final FocusNode _column;

  @override
  Rect get rect {
    final own = super.rect;
    return own.hasNaN ? _column.rect : own;
  }
}

/// An item of a list that stays in the tree while it has the focus, also when the user scrolls it out of view.
class _WhileFocused extends StatefulWidget {
  const _WhileFocused({required this.node, required this.child});

  final FocusNode node;
  final Widget child;

  @override
  State<_WhileFocused> createState() => _WhileFocusedState();
}

class _WhileFocusedState extends State<_WhileFocused> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.node.hasFocus;

  @override
  void initState() {
    super.initState();
    widget.node.addListener(updateKeepAlive);
  }

  @override
  void dispose() {
    widget.node.removeListener(updateKeepAlive);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

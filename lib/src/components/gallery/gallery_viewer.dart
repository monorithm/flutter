import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/drag.dart';
import '../../base/image_states.dart';
import '../../base/last_input.dart';
import '../../base/modal_surface.dart';
import '../../base/motion.dart';
import '../../base/spinner.dart';
import '../../base/text_style.dart';
import '../../base/zoom.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../icon_button/icon_button.dart';
import 'gallery_model.dart';
import 'gallery_parts.dart';
import 'photo_gesture.dart';
import 'photo_track.dart';

/// Opens the photos on the full screen. [shown] is the width in pixels of the photo in the gallery, and [tap] is the place of the
/// tap that opened the viewer.
Future<void> showGalleryViewer(BuildContext context, GalleryModel model, {required double shown, Offset? tap}) {
  final mono = context.mono;
  final close = FocusNode(debugLabel: 'close the viewer');
  return showModalSurface<void>(
    context: context,
    source: 'gallery',
    initialFocusNode: close,
    motion: ModalMotion(
      enter: mono.duration.base,
      exit: mono.duration.fast,
      enterCurve: mono.easing.easeOut,
      exitCurve: mono.easing.easeOut,
    ),
    builder: (context, animation) => FadeTransition(
      opacity: animation,
      // The viewer is dark in each theme.
      child: MonoTheme(
        brightness: Brightness.dark,
        child: ListenableBuilder(
          listenable: model,
          builder: (context, _) => GalleryViewer(model: model, shown: shown, tap: tap, closeNode: close),
        ),
      ),
    ),
  ).whenComplete(() => WidgetsBinding.instance.addPostFrameCallback((_) => close.dispose()));
}

/// The photos on the full screen, each one complete, with a zoom from 1 to 4 times.
class GalleryViewer extends StatefulWidget {
  /// Shows the photos of [model].
  const GalleryViewer({super.key, required this.model, required this.shown, this.tap, required this.closeNode});

  /// The photos.
  final GalleryModel model;

  /// The width in pixels of the photo in the gallery.
  final double shown;

  /// The place of the tap that opened the viewer. It is the first tap of a double tap.
  final Offset? tap;

  /// The focus of the action that closes the viewer.
  final FocusNode closeNode;

  @override
  State<GalleryViewer> createState() => _GalleryViewerState();
}

class _GalleryViewerState extends State<GalleryViewer> with SingleTickerProviderStateMixin, FocusRingState {
  /// Two taps in this time and at this distance are a double tap.
  static const Duration _doubleTime = Duration(milliseconds: 300); // ignore-rule: a time of the input, not a motion
  static const double _doubleDistance = 32;

  /// The change of the scale for one pixel of the wheel.
  static const double _wheel = 0.01;

  final GlobalKey<PhotoTrackState> _track = GlobalKey();
  final Map<Object, GlobalKey> _photos = {};
  final FocusNode _row = FocusNode(debugLabel: 'photos of the viewer');

  /// The way from the zoom at the start of a motion to the new zoom.
  late final AnimationController _way = AnimationController.unbounded(
    vsync: this,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  )..addListener(() => _drawn.value = Zoom.lerp(_from, _zoom, _way.value));

  /// The zoom, and the zoom that shows in this frame.
  Zoom _zoom = Zoom.rest;
  Zoom _from = Zoom.rest;
  final ValueNotifier<Zoom> _drawn = ValueNotifier(Zoom.rest);

  /// The fingers and the zoom at the start of this part of the gesture.
  ({Hands hands, Zoom zoom})? _start;
  Hands? _last;
  bool _zooms = false;

  Offset? _tap;
  Timer? _taps;
  Size _stage = Size.zero;
  bool _hovered = false;
  Object? _shownId;

  GalleryModel get _model => widget.model;
  bool get _hasZoom => _zoom.scale > 1;

  static Object? _idOf(GalleryViewer viewer) =>
      viewer.model.count == 0 ? null : (viewer.model.index, viewer.model.photos[viewer.model.index].id);

  @override
  void initState() {
    super.initState();
    _shownId = _idOf(widget);
    _model.addListener(_onModel);
    _row.addListener(() => focusChanged(_row.hasPrimaryFocus));
    if (widget.tap case final tap?) _remember(tap);
  }

  /// A different photo starts with no zoom, also when the app changes the photo.
  void _onModel() {
    if (_model.count == 0) {
      // The app removed each photo.
      if (ModalRoute.isCurrentOf(context) ?? false) unawaited(Navigator.of(context).maybePop());
      return;
    }
    final id = _idOf(widget);
    if (id == _shownId) return;
    _shownId = id;
    _start = null;
    _way.stop();
    _zoom = _from = _drawn.value = Zoom.rest;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _model.removeListener(_onModel);
    _taps?.cancel();
    _way.dispose();
    _drawn.dispose();
    _row.dispose();
    super.dispose();
  }

  /// The size of the complete photo in the stage.
  Size get _fitted {
    Size? found;
    void visit(RenderObject object) {
      if (object is RenderImage && object.image != null) {
        found = Size(object.image!.width.toDouble(), object.image!.height.toDouble());
      }
      object.visitChildren(visit);
    }

    if (_photos[_model.photos[_model.index].id]?.currentContext?.findRenderObject() case final object?) visit(object);
    return Zoom.fit(found ?? Size.zero, _stage);
  }

  Offset _fromCenter(Offset local) => local - _stage.center(Offset.zero);

  /// Goes to a zoom in the limits.
  void _go(Zoom zoom, {bool moves = true}) {
    final from = _drawn.value;
    setState(() => _zoom = zoom.settled(_fitted, _stage));
    if (from == _zoom) return;
    if (!moves || reducedMotionOf(context)) {
      _way.stop();
      _from = _drawn.value = _zoom;
      return;
    }
    _from = from;
    _way.value = 0;
    springTo(_way, 1, context.mono.spring.sheet, velocity: 0, precision: 0.001);
  }

  void _onHold(Hands hands) {
    _way.stop();
    _zooms = _hasZoom || hands.count > 1;
    _last = hands;
    if (_zooms) {
      _track.currentState?.release();
      final zoom = _start == null ? _drawn.value : _zoom;
      _start = (hands: hands, zoom: zoom);
      setState(() => _zoom = zoom);
    } else {
      _track.currentState?.hold();
    }
  }

  void _onMove(Hands hands) {
    if (!_zooms) {
      _track.currentState?.moveBy(hands.center.dx - _last!.center.dx);
      _last = hands;
      return;
    }
    // The app can change the photo in the middle of a gesture.
    final (hands: first, :zoom) = _start ??= (hands: hands, zoom: _zoom);
    var next = zoom;
    // The point between two fingers stays below them.
    if (first.distance > 0) next = next.at(_fromCenter(first.center), zoom.scale * hands.distance / first.distance);
    next = Zoom(scale: next.scale, move: next.move + hands.center - first.center);
    _holdAt(next);
  }

  void _holdAt(Zoom zoom) {
    final had = _hasZoom;
    _zoom = zoom;
    _drawn.value = zoom.stretched(_fitted, _stage);
    if (had != _hasZoom) setState(() {});
  }

  void _onRelease(Velocity velocity) {
    if (_zooms) {
      _start = null;
      _go(_zoom);
    } else {
      _track.currentState?.release(velocity.pixelsPerSecond.dx);
    }
    _zooms = false;
  }

  void _remember(Offset place) {
    _taps?.cancel();
    _tap = place;
    _taps = Timer(_doubleTime, () => _tap = null);
  }

  /// A double tap changes between the complete photo and 2 times, at the place of the tap.
  void _onTap(TapUpDetails details) {
    final before = _tap;
    if (before == null || (details.globalPosition - before).distance > _doubleDistance) {
      return _remember(details.globalPosition);
    }
    _tap = null;
    _go(_hasZoom ? Zoom.rest : _zoom.at(_fromCenter(details.localPosition), Zoom.tap));
  }

  void _onSignal(PointerSignalEvent event) {
    switch (event) {
      case PointerScaleEvent(:final scale):
        _go(_zoom.at(_fromCenter(event.localPosition), _zoom.scale * scale), moves: false);
      case PointerScrollEvent(:final scrollDelta):
        if (HardwareKeyboard.instance.isControlPressed) {
          final scale = _zoom.scale * math.exp(-scrollDelta.dy * _wheel);
          _go(_zoom.at(_fromCenter(event.localPosition), scale), moves: false);
        } else if (_hasZoom) {
          _go(Zoom(scale: _zoom.scale, move: _zoom.move - scrollDelta), moves: false);
        } else if (scrollDelta.dx.abs() > scrollDelta.dy.abs()) {
          _track.currentState?.turn(scrollDelta.dx);
        }
    }
  }

  // Two fingers on a trackpad are the same as two fingers on the photo, but with no zoom a movement to the side is a swipe.
  Hands? _pad;
  VelocityTracker? _padVelocity;

  void _onPadStart(PointerPanZoomStartEvent event) {
    _pad = (count: 2, center: event.localPosition, distance: 1);
    _padVelocity = ReleaseVelocityTracker.withKind(event.kind);
  }

  void _onPadMove(PointerPanZoomUpdateEvent event) {
    final start = _pad;
    if (start == null) return;
    final hands = (count: _start != null ? 2 : 1, center: start.center + event.localPan, distance: event.scale);
    _padVelocity?.addPosition(event.timeStamp, event.localPan);
    if (_last == null) {
      final isPinch = (event.scale - 1).abs() > 0.02;
      if (!isPinch && event.localPan.distance < GalleryGeometry(context.mono).dragSlop) return;
      if (!isPinch && !_hasZoom && event.localPan.dx.abs() <= event.localPan.dy.abs()) return;
      return _onHold((count: isPinch ? 2 : 1, center: hands.center, distance: event.scale));
    }
    _onMove(hands);
  }

  void _onPadEnd(PointerPanZoomEndEvent event) {
    if (_last != null && _pad != null) _onRelease(_padVelocity?.getVelocity() ?? Velocity.zero);
    _pad = _last = null;
  }

  void _select(int to) {
    final text = _model.select(context, to);
    if (text != null && mounted) announce(context, text);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent || keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final way = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
        _select(_model.index + way);
      case LogicalKeyboardKey.arrowLeft:
        _select(_model.index - way);
      case LogicalKeyboardKey.add || LogicalKeyboardKey.equal || LogicalKeyboardKey.numpadAdd:
        _go(_zoom.larger);
      case LogicalKeyboardKey.minus || LogicalKeyboardKey.numpadSubtract:
        _go(_zoom.smaller);
      case _:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = GalleryGeometry(mono);
    final words = MonoLocalizations.of(context);
    final space = MediaQuery.paddingOf(context);
    final gap = geometry.viewerBarGap;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final model = _model;
    if (model.count == 0) return ColoredBox(color: color.bg);
    final bar = Padding(
      // The bar stays out of the camera and of the round corners of a phone.
      padding: EdgeInsets.fromLTRB(
        math.max(gap, space.left),
        math.max(gap, space.top),
        math.max(gap, space.right),
        gap,
      ),
      child: Row(
        spacing: gap,
        children: [
          Expanded(
            child: ExcludeSemantics(
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: gap),
                child: Text(
                  model.counter(context),
                  maxLines: 1,
                  softWrap: false,
                  style: textStyleOf(context, MonoTextSize.small, color: color.fg2, code: true, tabular: true),
                ),
              ),
            ),
          ),
          MonoIconButton(
            label: words.galleryZoomOut,
            icon: const MonoIcon(MonoIcons.minus),
            onPressed: _hasZoom ? () => _go(_zoom.smaller) : null,
          ),
          MonoIconButton(
            label: words.galleryZoomIn,
            icon: const MonoIcon(MonoIcons.plus),
            onPressed: _zoom.scale < Zoom.max ? () => _go(_zoom.larger) : null,
          ),
          MonoIconButton(
            label: words.galleryClose,
            icon: const MonoIcon(MonoIcons.close),
            focusNode: widget.closeNode,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
    final photos = Focus(
      focusNode: _row,
      canRequestFocus: true,
      skipTraversal: model.count < 2,
      includeSemantics: false,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        role: SemanticsRole.list,
        value: model.count > 1 && model.photos[model.index].alt != null ? model.positionOf(context, model.index) : null,
        onScrollLeft: model.count > 1 && !isRtl ? () => _swipe(1) : null,
        onScrollRight: model.count > 1 && !isRtl ? () => _swipe(-1) : null,
        child: LayoutBuilder(
          builder: (context, box) {
            if (_stage != box.biggest) {
              _stage = box.biggest;
              // A photo with zoom stays in view, for example after a turn of the phone.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _hasZoom && _start == null) _go(_zoom, moves: false);
              });
            }
            return PhotoTrack(
              key: _track,
              index: model.index,
              count: model.count,
              loadsNear: true,
              takesFingers: false,
              onSwipe: (to) => model.swipe(context, to),
              itemBuilder: _item,
            );
          },
        ),
      ),
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      role: SemanticsRole.dialog,
      label: model.title,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          onKeyEvent: _onKey,
          child: ColoredBox(
            color: color.bg,
            child: DefaultTextStyle(
              style: textStyleOf(context, MonoTextSize.body, color: color.fg),
              child: Column(
                children: [
                  bar,
                  Expanded(
                    child: MouseRegion(
                      cursor: _hasZoom ? SystemMouseCursors.grab : MouseCursor.defer,
                      onEnter: (_) => setState(() => _hovered = true),
                      onExit: (_) => setState(() => _hovered = false),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Listener(
                            onPointerSignal: _onSignal,
                            onPointerPanZoomStart: _onPadStart,
                            onPointerPanZoomUpdate: _onPadMove,
                            onPointerPanZoomEnd: _onPadEnd,
                            child: RawGestureDetector(
                              excludeFromSemantics: true,
                              behavior: HitTestBehavior.opaque,
                              gestures: {
                                PhotoGestureRecognizer: GestureRecognizerFactoryWithHandlers<PhotoGestureRecognizer>(
                                  () => PhotoGestureRecognizer(debugOwner: this),
                                  (hands) => hands
                                    ..hasZoom = (() => _hasZoom)
                                    ..slop = geometry.dragSlop
                                    ..onHold = _onHold
                                    ..onMove = _onMove
                                    ..onRelease = (velocity) {
                                      _onRelease(velocity);
                                      _last = null;
                                    },
                                ),
                                TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                                  () => TapGestureRecognizer(debugOwner: this),
                                  (tap) => tap.onTapUp = _onTap,
                                ),
                              },
                              child: photos,
                            ),
                          ),
                          for (final isNext in const [false, true])
                            if (model.count > 1)
                              GalleryArrow(
                                model: model,
                                isNext: isNext,
                                visible: _hovered,
                                inset: isNext == isRtl ? space.left : space.right,
                                onGo: _select,
                              ),
                          PhotoRing(show: showsRing),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _swipe(int step) => _model.swipe(context, _model.index + step);

  Widget _item(BuildContext context, int i) {
    final photo = _model.photos[i];
    final isCurrent = i == _model.index;
    final view = _ViewerPhoto(
      photo: photo,
      shown: widget.shown,
      stage: _stage,
      // A photo with zoom needs more pixels.
      scale: isCurrent ? _zoom.scale.clamp(1, Zoom.max) : 1,
      onRetry: _row.requestFocus,
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.listItem,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        image: true,
        label: _model.altOf(context, i),
        child: ClipRect(
          child: ValueListenableBuilder<Zoom>(
            valueListenable: isCurrent ? _drawn : const AlwaysStoppedAnimation(Zoom.rest),
            builder: (context, zoom, child) => Transform.translate(
              offset: zoom.move,
              child: Transform.scale(scale: zoom.scale, child: child),
            ),
            child: KeyedSubtree(key: _photos[photo.id] ??= GlobalKey(), child: view),
          ),
        ),
      ),
    );
  }
}

/// One complete photo. The photo of the gallery shows until the larger one is loaded.
class _ViewerPhoto extends StatefulWidget {
  const _ViewerPhoto({
    required this.photo,
    required this.shown,
    required this.stage,
    required this.scale,
    required this.onRetry,
  });

  final MonoGalleryPhoto photo;
  final double shown;
  final Size stage;
  final double scale;
  final VoidCallback onRetry;

  @override
  State<_ViewerPhoto> createState() => _ViewerPhotoState();
}

class _ViewerPhotoState extends State<_ViewerPhoto> {
  ImageState _state = ImageState.loading;
  int _attempt = 0;
  double _pixels = 0;

  /// The last size that showed. It stays when a larger one does not load.
  ImageProvider? _good;
  bool _isLargest = false;

  @override
  void didUpdateWidget(_ViewerPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.id == widget.photo.id) return;
    _state = ImageState.loading;
    _good = null;
    _isLargest = false;
    _pixels = 0;
  }

  void _onState(ImageProvider source, ImageState state) => setState(() {
    if (state == ImageState.loaded) {
      _good = source;
    } else if (state == ImageState.failed && _good != null) {
      _isLargest = true;
      return;
    }
    _state = state;
  });

  void _retry() {
    // The action goes away, and the focus must stay in the viewer.
    widget.onRetry();
    setState(() {
      _state = ImageState.loading;
      _attempt++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final words = MonoLocalizations.of(context);
    final photo = widget.photo;
    if (_state == ImageState.failed) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: GalleryGeometry(mono).photoGap,
            children: [
              Text(
                words.galleryFailed,
                textAlign: TextAlign.center,
                style: textStyleOf(context, MonoTextSize.small, color: mono.color.fg2),
              ),
              MonoButton(size: MonoButtonSize.sm, onPressed: _retry, child: Text(words.galleryRetry)),
            ],
          ),
        ),
      );
    }
    final box = widget.stage * widget.scale;
    // A photo with more pixels stays when the zoom becomes smaller.
    _pixels = math.max(_pixels, box.width * MediaQuery.devicePixelRatioOf(context));
    final good = _good;
    final source = _isLargest && good != null ? good : photo.source(_pixels);
    final small = good ?? (photo.sizes == null ? photo.thumbnail : photo.source(widget.shown));
    return Stack(
      fit: StackFit.expand,
      children: [
        ImageStates(
          image: source,
          fit: BoxFit.contain,
          resizes: photo.sizes == null,
          box: box,
          retryCount: _attempt,
          fades: small == null && !reducedMotionOf(context),
          placeholder: (context, state) => small == null
              ? const SizedBox.expand()
              : ImageStates(
                  image: small,
                  fit: BoxFit.contain,
                  resizes: false,
                  fades: false,
                  placeholder: (context, state) => const SizedBox.expand(),
                ),
          onStateChanged: (state) => _onState(source, state),
        ),
        if (_state == ImageState.loading)
          Center(
            child: Semantics(
              label: words.galleryLoading,
              child: Spinner(color: mono.color.fg2),
            ),
          ),
      ],
    );
  }
}

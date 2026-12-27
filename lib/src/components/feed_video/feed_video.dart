import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/cross_fade.dart';
import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/media_area.dart';
import '../../base/media_button.dart';
import '../../base/motion.dart';
import '../../base/playback.dart';
import '../../base/playback_session.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../button/button_look.dart';
import '../icon_button/icon_button.dart';
import '../image_frame/image_frame.dart';
import '../video_player/video_center.dart';
import 'feed_action.dart';
import 'feed_areas.dart';
import 'feed_parts.dart';

export '../../base/playback.dart' show MonoPlayback, MonoPlaybackState, MonoVideoPlayback;
export 'feed_action.dart' show MonoFeedAction;
export 'video_feed.dart' show MonoVideoFeed, MonoVideoFeedController;

/// One post of a feed of videos. Its video starts without sound when 60 % of it is in view, and it stops when it goes out of
/// view. One video plays at a time.
///
/// Put the posts in a [MonoVideoFeed], or put one post in a page or in a list. With reduced motion or with the data saver, the
/// video starts only after a press.
///
/// ```dart
/// MonoFeedVideo(
///   key: ValueKey(post.id),
///   label: 'New bags, by Alex Kim',
///   createPlayback: () => BagVideo(post.address),
///   poster: NetworkImage(post.poster),
///   heading: const Text('For you'),
///   information: const [MonoIdentityLine(name: 'Alex Kim'), Text('New bags are available.')],
///   actions: [MonoFeedAction(label: 'Share', icon: const MonoIcon(MonoIcons.share), onPressed: share)],
/// )
/// ```
class MonoFeedVideo extends StatefulWidget {
  /// Makes a post for the video [label].
  const MonoFeedVideo({
    super.key,
    required this.label,
    required this.createPlayback,
    this.poster,
    this.duration,
    this.ratio = MonoImageFrameRatio.story,
    this.heading,
    this.actions = const [],
    this.information = const [],
    this.dataSaver = false,
    this.onPlay,
    this.onPause,
    this.onError,
  });

  /// The name of the video, for example "New bags, by Alex Kim".
  final String label;

  /// Makes the video of the app. The post calls it when it comes near, or at the press with reduced motion or the data saver.
  /// The post disposes the object. Give the post a different key for a different video.
  final MonoVideoPlayback Function() createPlayback;

  /// The first picture. It shows before the start.
  final ImageProvider? poster;

  /// The length. It shows below the play icon of a video that does not start.
  final Duration? duration;

  /// The ratio of the video. In a feed on a phone, the picture fills the screen: a video that is not 9:16 then shows complete.
  final MonoImageFrameRatio ratio;

  /// The part at the top, for example the name of the feed, or a control with the names of two feeds. It is on a dark shade: a
  /// component in it has the dark theme.
  final Widget? heading;

  /// The actions of the post. Each one is a [MonoFeedAction].
  final List<Widget> actions;

  /// The author, the text, and the links, one below the other. They are on a dark shade: a component in them has the dark
  /// theme. A long text scrolls. When a low picture of a page has no space for one line, they are below the picture, with the
  /// theme of the page.
  final List<Widget> information;

  /// True: the video starts only after a press, and a label tells it. The SDK does not know the option of the phone, thus the
  /// app gives it.
  final bool dataSaver;

  /// Called when the video starts to play.
  final VoidCallback? onPlay;

  /// Called when the video stops: the user paused it, it went out of view, or the post went away. A video that fails calls
  /// [onError] and not this.
  final VoidCallback? onPause;

  /// Called when the video cannot play.
  final VoidCallback? onError;

  @override
  State<MonoFeedVideo> createState() => _MonoFeedVideoState();
}

/// What the post shows of the state of its video.
typedef _Shown = ({bool isOn, bool isWaiting, bool isFailed, bool isAtStart, Duration? length});

class _MonoFeedVideoState extends State<MonoFeedVideo> with WidgetsBindingObserver implements FeedPost {
  late final PlaybackSession _session = PlaybackSession(onEvent: _onEvent, loops: true, hasSound: feedSound.value)
    ..givenDuration = widget.duration;
  late final FeedVideoEntry _entry = FeedVideoEntry(
    box: () => _picture.currentContext?.findRenderObject() as RenderBox?,
    onView: _onView,
  );
  final GlobalKey _picture = GlobalKey(debugLabel: 'post picture');
  final FocusNode _surface = FocusNode(debugLabel: 'post');
  final FocusNode _retry = FocusNode(debugLabel: 'post retry');
  MonoVideoPlayback? _video;
  FeedPosts? _feed;
  PageStorageBucket? _storage;

  /// The time at which the post went away. The new object goes there when it knows its length.
  Duration? _resume;

  /// The video waits for a press.
  bool _isQuiet = false;

  /// This video is the one that plays.
  bool _isLive = false;

  /// The video is in view and does not play: the user or a different item stopped it.
  bool _isStopped = false;

  /// The video showed a picture. Before it, the poster shows.
  bool _hasPicture = false;
  late _Shown _shown = _read();

  /// The video started, and the app does not know of a stop.
  bool _isRunning = false;

  /// A screen reader told the failure since the video came into view.
  bool _isTold = false;

  /// The key of the post in its feed.
  Key? _placeKey;

  /// With no key, nobody knows which post comes back: the post then keeps no time.
  Object? get _id => widget.key == null && _placeKey == null ? null : (MonoFeedVideo, _placeKey, widget.key);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session.addListener(_onSession);
    feedSound.addListener(_onSound);
    FeedAreas.instance.add(_entry);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final place = FeedPlace.maybeOf(context);
    if (_feed != place?.feed) _feed?.remove(this);
    _feed = place?.feed?..put(place!.index, this);
    _placeKey = place?.key;
    _entry
      ..area = place?.feed.area ?? FeedArea.ofRoute(ModalRoute.of(context))
      ..isActive = TickerMode.valuesOf(context).enabled && Visibility.of(context);
    if (_storage == null) {
      _storage = PageStorage.maybeOf(context);
      if (_id case final id?) _resume = _storage?.readState(context, identifier: id) as Duration?;
    }
    _setQuiet();
  }

  @override
  void didUpdateWidget(MonoFeedVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    _session.givenDuration = widget.duration;
    _shown = _read();
    if (oldWidget.dataSaver != widget.dataSaver) _setQuiet();
  }

  /// Only iOS has this option.
  @override
  void didChangeAccessibilityFeatures() => setState(_setQuiet);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FeedAreas.instance.remove(_entry);
    feedSound.removeListener(_onSound);
    _feed?.remove(this);
    final time = _resume ?? _session.position;
    if (_id case final id? when time > Duration.zero) _storage?.writeState(context, time, identifier: id);
    if (_isRunning) {
      _isRunning = false;
      if (widget.onPause case final onPause?) scheduleMicrotask(onPause);
    }
    _session.dispose();
    _video?.dispose();
    _surface.dispose();
    _retry.dispose();
    super.dispose();
  }

  void _setQuiet() {
    final isQuiet =
        widget.dataSaver ||
        reducedMotionOf(context) ||
        !WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.autoPlayVideos;
    final isNew = isQuiet != _isQuiet;
    _isQuiet = isQuiet;
    // The post in view and the posts at its sides load, but not before the press of the user in a quiet post.
    if (!isQuiet) _create();
    if (!isNew || !_isLive) return;
    scheduleMicrotask(() {
      if (!mounted || !_isLive || _isQuiet != isQuiet) return;
      isQuiet ? _session.pause() : _begin();
    });
  }

  void _create() {
    if (_video != null) return;
    final video = _video = widget.createPlayback()..setMuted(!feedSound.value);
    _session.playback = video;
  }

  _Shown _read() => (
    isOn: _session.isOn,
    isWaiting: _session.isWaiting,
    isFailed: _session.isFailed,
    isAtStart: _session.position == Duration.zero && _resume == null,
    length: _session.duration,
  );

  void _onSession() {
    if (_resume case final resume? when _video?.state.duration != null && !_session.isFailed) {
      _resume = null;
      _session.seek(resume);
    }
    final hadPicture = _hasPicture;
    // The time of the library, and not the target of a move: the library can still load the picture there.
    if (_video?.state case final state? when !state.isWaiting) {
      // Before the move to the kept time, the picture is the one of the start.
      if (state.position > Duration.zero || state.isPlaying && _resume == null) _hasPicture = true;
    }
    final before = _shown;
    final now = _read();
    if (before == now && hadPicture == _hasPicture) return;
    setState(() => _shown = now);
    if (before.isFailed == now.isFailed) return;
    if (!now.isFailed) {
      _isTold = false;
    } else if (_entry.isActive && partInView(_entry.box()) >= FeedAreas.minPart) {
      _tellFailure();
    }
    // The control with the focus goes away. The focus then goes to the control that replaces it.
    if (!(now.isFailed ? _surface : _retry).hasFocus) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) takeFocus();
    });
  }

  void _tellFailure() {
    if (_isTold || !_shown.isFailed) return;
    _isTold = true;
    announce(context, MonoLocalizations.of(context).feedVideoFailed);
  }

  void _onEvent(PlaybackEvent event) {
    switch (event) {
      case PlaybackEvent.play:
        _isRunning = true;
        if (_isStopped && mounted) setState(() => _isStopped = false);
        widget.onPlay?.call();
      case PlaybackEvent.pause:
        // The event of a post that went out of view comes later: this post has no play icon.
        if (_isLive && mounted) setState(() => _isStopped = true);
        if (_isRunning) widget.onPause?.call();
        _isRunning = false;
      case PlaybackEvent.end:
        break;
      case PlaybackEvent.failure:
        _isRunning = false;
        widget.onError?.call();
    }
  }

  void _onSound() {
    final isOn = feedSound.value;
    _video?.setMuted(!isOn);
    _session.hasSound = isOn;
    setState(() {});
  }

  void _onView(FeedView view) {
    // A post that failed out of view tells it when it comes into view.
    view == FeedView.none ? _isTold = false : _tellFailure();
    final isLive = view == FeedView.plays;
    if (isLive == _isLive) return;
    _isLive = isLive;
    if (isLive) {
      if (!_isQuiet) _begin();
      return;
    }
    if (_session.isOn) _session.pause();
    setState(() => _isStopped = false);
  }

  void _begin() {
    _create();
    if (!_session.isOn) _session.play();
  }

  /// A press on the picture, on the text, or on the name of the feed.
  void _press() {
    // The picture of a video that failed is not a control.
    if (_session.isFailed) return;
    emitMoment(context, MonoMoment.press, source: 'feed-video');
    if (_session.isOn) {
      _session.pause();
      setState(() => _isStopped = true);
      return;
    }
    _choose();
    _begin();
  }

  /// The user pressed this video, thus the video that played stops.
  void _choose() {
    FeedAreas.instance.choose(_entry);
    _isLive = true;
  }

  void _toggleSound() {
    final isOn = feedSound.value;
    emitMoment(context, MonoMoment.toggle, source: 'feed-video', variant: isOn ? 'off' : 'on');
    feedSound.value = !isOn;
  }

  void _tryAgain() {
    _choose();
    _session
      ..retry()
      ..play();
  }

  @override
  void takeFocus() => (_shown.isFailed ? _retry : _surface).requestFocus();

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = FeedVideoGeometry(mono);
    final window = MediaQuery.sizeOf(context);
    final isPhone = window.width < mono.breakpoint.tablet;
    final isInFeed = FeedPlace.maybeOf(context) != null;
    final ratio = widget.ratio.value;
    // With no feed, a low picture has no space for the actions.
    final isLow = widget.ratio == MonoImageFrameRatio.square || widget.ratio == MonoImageFrameRatio.wide;
    final isNext = widget.actions.isNotEmpty && (!isPhone || !isInFeed && isLow);
    final insets = isInFeed && isPhone ? MediaQuery.paddingOf(context) : EdgeInsets.zero;
    Widget pictureWith(List<Widget> information) => _buildPicture(
      isPhone: isPhone,
      isInFeed: isInFeed,
      insets: insets,
      information: information,
      // The end side stays free for the actions.
      end: isPhone && (isInFeed || !isLow || !isNext) && !isNext
          ? geometry.informationPaddingEnd
          : geometry.informationPaddingStart,
      actions: isNext ? const [] : widget.actions,
    );
    final Widget post;
    if (isInFeed) {
      final picture = pictureWith(widget.information);
      post = isPhone
          ? picture
          // The video is a card in the page, thus it stays out of the status bar and of the home indicator.
          : Padding(
              padding: MediaQuery.paddingOf(context),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = constraints.biggest;
                  final side = geometry.controlSize + 2 * geometry.actionsGapWide;
                  final width = math.max(
                    0.0,
                    math.min(size.width - 2 * side, (size.height - 2 * mono.space.x4) * ratio),
                  );
                  return Stack(
                    children: [
                      Center(
                        child: SizedBox(width: width, height: width / ratio, child: picture),
                      ),
                      if (isNext)
                        PositionedDirectional(
                          start: (size.width + width) / 2 + geometry.actionsGapWide,
                          end: 0,
                          top: mono.space.x4,
                          bottom: mono.space.x4,
                          child: CustomSingleChildLayout(
                            delegate: ActionsPlace(
                              pictureHeight: width / ratio,
                              offset: geometry.informationOffset,
                              isRtl: Directionality.of(context) == TextDirection.rtl,
                            ),
                            child: _rail(isOnPicture: false, scrolls: true),
                          ),
                        ),
                    ],
                  );
                },
              ),
            );
    } else {
      Widget frameWith(List<Widget> information) => AspectRatio(aspectRatio: ratio, child: pictureWith(information));
      // The picture is never higher than the window.
      final widest = window.height * ratio;
      final frame = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: widest),
        child: !isLow || widget.information.isEmpty
            ? frameWith(widget.information)
            : LayoutBuilder(
                builder: (context, constraints) {
                  final height = math.min(constraints.maxWidth, widest) / ratio;
                  final top =
                      geometry.topOffset +
                      math.max(geometry.controlSize, widget.heading == null ? 0 : lineOf(context, MonoTextSize.body));
                  final least = leastInformation(context);
                  // One line has a place below the heading and below the play icon.
                  if (height - math.max(top, (height + geometry.centerIcon) / 2) >= least) {
                    return frameWith(widget.information);
                  }
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: geometry.informationGap,
                    children: [
                      frameWith(const []),
                      DefaultTextStyle.merge(
                        style: textStyleOf(context, MonoTextSize.small),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: geometry.informationGap,
                          children: widget.information,
                        ),
                      ),
                    ],
                  );
                },
              ),
      );
      post = Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: isNext
            ? PictureAndActions(
                offset: geometry.informationOffset,
                children: [
                  Flexible(child: frame),
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: geometry.actionsGapWide,
                      // The space for the focus ring.
                      end: mono.space.x1,
                    ),
                    child: _rail(isOnPicture: false, scrolls: false),
                  ),
                ],
              )
            : frame,
      );
    }
    return Semantics(container: true, explicitChildNodes: true, label: widget.label, child: post);
  }

  /// The actions, one below the other. With [scrolls], they have a place of a limited height and scroll in it.
  Widget _rail({required bool isOnPicture, required bool scrolls}) {
    final rail = FeedActionLook(
      isOnPicture: isOnPicture,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: MonoLocalizations.of(context).feedVideoActions,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: FeedVideoGeometry(context.mono).actionGap,
          children: widget.actions,
        ),
      ),
    );
    if (!scrolls) return rail;
    final mono = context.mono;
    final geometry = FeedVideoGeometry(mono);
    return CustomPaint(
      painter: isOnPicture
          ? ActionsShade(color: mono.color.mediaScrim, spread: geometry.actionsFade, blur: geometry.actionsBlur)
          : null,
      child: ClipRect(
        clipper: const RailClipper(),
        child: SingleChildScrollView(
          primary: false,
          reverse: true,
          clipBehavior: Clip.none,
          physics: const ClampingScrollPhysics(),
          child: rail,
        ),
      ),
    );
  }

  Widget _buildPicture({
    required bool isPhone,
    required bool isInFeed,
    required EdgeInsets insets,
    required double end,
    required List<Widget> information,
    required List<Widget> actions,
  }) => MonoTheme(
    brightness: Brightness.dark,
    child: Builder(
      builder: (context) {
        final mono = context.mono;
        final geometry = FeedVideoGeometry(mono);
        final isComplete = isInFeed && isPhone && widget.ratio != MonoImageFrameRatio.story;
        final isFailed = _shown.isFailed;
        return ClipRRect(
          key: _picture,
          borderRadius: BorderRadius.circular(isPhone ? 0 : mono.radius.lg),
          child: ColoredBox(
            color: mono.color.mediaGround,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ExcludeSemantics(child: _film(isComplete ? BoxFit.contain : BoxFit.cover)),
                if (isFailed)
                  ..._failure(context, insets, end, information)
                else
                  ..._parts(context, insets, end, information),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: insets.bottom,
                  height: geometry.progressHeight,
                  child: IgnorePointer(child: _progress(mono)),
                ),
                if (actions.isNotEmpty)
                  PositionedDirectional(
                    end:
                        geometry.actionsInset +
                        (Directionality.of(context) == TextDirection.ltr ? insets.right : insets.left),
                    top: insets.top + geometry.topOffset + geometry.controlSize,
                    bottom: insets.bottom + geometry.actionsOffset,
                    child: Align(alignment: Alignment.bottomCenter, child: _rail(isOnPicture: true, scrolls: true)),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _film(BoxFit fit) {
    final video = _video;
    final poster = widget.poster;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (video != null)
          ListenableBuilder(
            listenable: video,
            builder: (context, child) => LayoutBuilder(
              builder: (context, constraints) {
                final box = constraints.biggest;
                final ratio = pictureRatioOf(video) ?? widget.ratio.value;
                final size = applyBoxFit(fit, Size(ratio, 1), box);
                final source = size.source;
                // The size of the complete picture. The part out of the box does not show.
                final scale = source.width == 0 ? 0.0 : size.destination.width / source.width;
                return OverflowBox(
                  minWidth: 0,
                  minHeight: 0,
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: SizedBox(width: ratio * scale, height: scale, child: child),
                );
              },
            ),
            child: RepaintBoundary(child: Builder(builder: video.buildPicture)),
          ),
        if (poster != null && !_hasPicture)
          Image(
            image: poster,
            fit: fit,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox.expand(),
          ),
      ],
    );
  }

  Widget _progress(MonoTokens mono) => ColoredBox(
    color: mono.color.mediaTrack,
    child: ListenableBuilder(
      listenable: _session,
      builder: (context, child) {
        final length = _session.duration?.inMicroseconds ?? 0;
        return FractionallySizedBox(
          alignment: Alignment.centerLeft, // ignore-rule: the line starts at the left in each language
          widthFactor: length > 0 ? (_session.position.inMicroseconds / length).clamp(0, 1) : 0,
          child: child,
        );
      },
      child: ColoredBox(color: mono.color.mediaFg),
    ),
  );

  Widget _top(BuildContext context, EdgeInsets insets, {required Widget? control, bool isPill = false}) {
    final mono = context.mono;
    // With a large text, the pill has no space next to the heading.
    final isBelow = isPill && isLargeText(context);
    final geometry = FeedVideoGeometry(mono);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    // The start space is for a text. A button with no fill has its own space, thus its icon is as far from the edge as the
    // icon of the sound. The focus ring of a large button keeps its space.
    final start = switch (widget.heading) {
      MonoIconButton(variant: MonoIconButtonVariant.ghost, :final size) => math.max(
        geometry.topPaddingEnd + (geometry.controlSize - math.max(buttonHeight(mono, size), mono.size.targetMin)) / 2,
        mono.focus.ringOffset + mono.focus.ringWidth,
      ),
      _ => geometry.topPaddingStart,
    };
    final heading = ConstrainedBox(
      constraints: BoxConstraints(minHeight: geometry.controlSize),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: DefaultTextStyle.merge(
          style: textStyleOf(context, MonoTextSize.body, color: mono.color.mediaFg, weight: mono.fontWeight.strong),
          // The heading has its own height, also when it wants all the space, for example an Align.
          child: UnconstrainedBox(
            constrainedAxis: Axis.horizontal,
            alignment: AlignmentDirectional.topStart,
            clipBehavior: Clip.hardEdge,
            child: MediaArea(child: widget.heading ?? const SizedBox.shrink()),
          ),
        ),
      ),
    );
    return GestureDetector(
      onTap: _shown.isFailed ? null : _press,
      excludeFromSemantics: true,
      child: CustomPaint(
        painter: EdgeShade(
          color: mono.color.mediaScrim,
          fade: geometry.topFade,
          below: geometry.topPaddingBottom,
          fadesUp: false,
        ),
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: start + (isRtl ? insets.right : insets.left),
            end: geometry.topPaddingEnd + (isRtl ? insets.left : insets.right),
            top: geometry.topOffset + insets.top,
          ),
          child: isBelow
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: mono.space.x2,
                  children: [heading, ?control],
                )
              : Row(
                  spacing: mono.space.x2,
                  children: [
                    Expanded(child: heading),
                    ?control,
                  ],
                ),
        ),
      ),
    );
  }

  Widget _sound(BuildContext context) {
    final words = MonoLocalizations.of(context);
    final geometry = FeedVideoGeometry(context.mono);
    final isOn = feedSound.value;
    return MediaButton(
      source: 'feed-video',
      look: MediaButtonLook.bare,
      size: geometry.controlSize,
      iconSize: geometry.soundIcon,
      label: isOn ? words.feedVideoSoundOff : words.feedVideoSoundOn,
      moment: null,
      onPressed: _toggleSound,
      icon: IconSwap(id: isOn, icon: MonoIcon(isOn ? MonoIcons.volume : MonoIcons.mute)),
    );
  }

  Widget _pill(BuildContext context, String text) {
    final mono = context.mono;
    final geometry = FeedVideoGeometry(mono);
    return DecoratedBox(
      decoration: BoxDecoration(color: mono.color.mediaScrim, borderRadius: BorderRadius.circular(mono.radius.full)),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: geometry.lengthHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: geometry.lengthPadding),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              text,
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
    );
  }

  Widget _information(
    BuildContext context,
    EdgeInsets insets,
    double end,
    List<Widget> information, {
    required bool hasShade,
  }) {
    final geometry = FeedVideoGeometry(context.mono);
    return FeedInformation(
      hasShade: hasShade,
      onPress: _shown.isFailed ? null : _press,
      padding:
          EdgeInsetsDirectional.only(
            start: geometry.informationPaddingStart,
            end: end,
            bottom: geometry.informationOffset,
          ).resolve(Directionality.of(context)) +
          insets.copyWith(top: 0),
      children: information,
    );
  }

  List<Widget> _parts(BuildContext context, EdgeInsets insets, double end, List<Widget> information) {
    final mono = context.mono;
    final geometry = FeedVideoGeometry(mono);
    final words = MonoLocalizations.of(context);
    final (:isOn, :isWaiting, isFailed: _, :isAtStart, :length) = _shown;
    final isIdle = !isOn && !isWaiting;
    // The state before the first press of a video that does not start.
    final isFirst = isIdle && _isQuiet && isAtStart;
    final hasIcon = isIdle && (_isStopped || _isQuiet);
    final time = isFirst && length != null ? MonoFormats.of(context).clock(length) : null;
    return [
      Pressable(
        source: 'feed-video',
        label: isOn ? words.feedVideoPause : words.feedVideoPlay,
        hint: time,
        moment: null,
        target: false,
        focusNode: _surface,
        onPressed: _press,
        builder: (context, state) => Padding(
          padding: EdgeInsets.all(mono.focus.ringWidth + 2 * mono.focus.ringOffset),
          child: FocusRing(
            show: state.ring,
            radius: mono.radius.md,
            form: FocusRingForm.media,
            child: const SizedBox.expand(),
          ),
        ),
      ),
      CustomMultiChildLayout(
        delegate: FeedPartsLayout(
          lengthTop: geometry.centerSize / 2 + geometry.centerGap,
          fade: geometry.informationFade,
          least: leastInformation(context) + insets.bottom,
        ),
        children: [
          // The circle is below the texts, and the triangle is above their shades.
          if (hasIcon)
            LayoutId(
              id: FeedPart.circle,
              child: IgnorePointer(
                child: MediaCircle(fill: mono.color.mediaScrim, child: const SizedBox.shrink()),
              ),
            ),
          if (time != null)
            LayoutId(
              id: FeedPart.length,
              // The picture tells it also when it does not show.
              child: IgnorePointer(child: ExcludeSemantics(child: _pill(context, time))),
            ),
          if (information.isNotEmpty)
            LayoutId(id: FeedPart.information, child: _information(context, insets, end, information, hasShade: true)),
          LayoutId(
            id: FeedPart.top,
            child: _top(
              context,
              insets,
              isPill: isFirst,
              control: !isFirst
                  ? _sound(context)
                  : widget.dataSaver
                  ? Padding(
                      padding: EdgeInsetsDirectional.only(end: geometry.topPaddingStart - geometry.topPaddingEnd),
                      child: _pill(context, words.feedVideoSaver),
                    )
                  : null,
            ),
          ),
          if (isWaiting || hasIcon)
            LayoutId(
              id: FeedPart.center,
              child: IgnorePointer(
                child: isWaiting
                    ? VideoCenterSpinner(label: words.feedVideoLoading)
                    : ExcludeSemantics(
                        child: DefaultTextStyle.merge(
                          style: TextStyle(color: mono.color.mediaFg),
                          child: IconSize(size: geometry.centerIcon, child: const MonoIcon(MonoIcons.playFilled)),
                        ),
                      ),
              ),
            ),
        ],
      ),
    ];
  }

  /// The shade is on the complete picture. The problem and Try again keep their size, and a long information scrolls below
  /// them. In a low picture with a large text, all the parts scroll.
  List<Widget> _failure(BuildContext context, EdgeInsets insets, double end, List<Widget> information) {
    final mono = context.mono;
    final words = MonoLocalizations.of(context);
    return [
      ColoredBox(color: mono.color.mediaShade),
      LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          primary: false,
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _top(context, insets, control: _sound(context)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: mono.space.x4, vertical: mono.space.x2),
                  child: Column(
                    spacing: mono.space.x2,
                    children: [
                      DirectedText(
                        words.feedVideoFailed,
                        align: TextAlign.center,
                        style: textStyleOf(context, MonoTextSize.caption, color: mono.color.mediaFg),
                      ),
                      MonoButton(
                        size: MonoButtonSize.sm,
                        focusNode: _retry,
                        onPressed: _tryAgain,
                        child: Text(words.feedVideoRetry),
                      ),
                    ],
                  ),
                ),
                if (information.isEmpty)
                  const SizedBox.shrink()
                else
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: constraints.maxHeight * _failedPart),
                    child: _information(context, insets, end, information, hasShade: false),
                  ),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  /// The largest part of the picture for the information of a video that failed.
  static const double _failedPart = 0.4;
}

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/status_bar_style.dart';
import '../../base/follow_opener.dart';
import '../../base/playback.dart';
import '../../base/playback_session.dart';
import '../../theme/mono_theme.dart';
import 'video_view.dart';

export '../../base/playback.dart' show MonoPlayback, MonoPlaybackState, MonoVideoPlayback;

/// A player of one video on a page: Play, the timeline, the sound, the captions, and the full screen.
///
/// The app gives the video in a [MonoVideoPlayback]. The player always has the ratio 16:9, and it takes the width that it
/// gets. Give it 280 px or more. Its surface is dark in the two themes. When the video plays with sound, the item with sound
/// that played before stops.
///
/// The sound and the captions that the user set stay with the video object. Thus a player that comes back in a list shows them.
///
/// ```dart
/// MonoVideoPlayer(
///   label: 'How we make a bag',
///   playback: video,
///   poster: const NetworkImage('https://example.com/bag.jpg'),
///   hasCaptions: true,
/// )
/// ```
class MonoVideoPlayer extends StatefulWidget {
  /// Makes a player for the video [label].
  const MonoVideoPlayer({
    super.key,
    required this.label,
    required this.playback,
    this.poster,
    this.duration,
    this.hasCaptions = false,
    this.captionsLocale,
    this.initialCaptions = false,
    this.onCaptionsChanged,
    this.initialMuted = false,
    this.onMutedChanged,
    this.onFullScreenChanged,
    this.onPictureInPicture,
    this.onPlay,
    this.onPause,
    this.onEnded,
    this.onError,
  });

  /// The name of the video for a screen reader.
  final String label;

  /// The video of the app. Null: the app does not have it now. A press on Play then waits for it. A new object is a new video:
  /// it starts at its beginning, and it does not play.
  final MonoVideoPlayback? playback;

  /// The picture before the first play. With no poster, the first picture of the video shows.
  final ImageProvider? poster;

  /// The length. Give it when the app knows it: it then shows before the video loads.
  final Duration? duration;

  /// True when the video has captions. The player then has their control.
  final bool hasCaptions;

  /// The language of the captions, when it is not the language of the app.
  final Locale? captionsLocale;

  /// True: the captions are on at the start. The last option of the user for the same video object comes before it.
  final bool initialCaptions;

  /// Called when the user sets the captions on or off. The app can keep the option.
  final ValueChanged<bool>? onCaptionsChanged;

  /// True: the video starts with no sound. The last option of the user for the same video object comes before it.
  final bool initialMuted;

  /// Called when the user sets the sound off or on. The app can keep the option.
  final ValueChanged<bool>? onMutedChanged;

  /// Called when the player goes to the full window and back, also when the player goes away in the full window. The app can
  /// then turn the phone, or change the window of a computer to the full screen: the SDK has no function for the second one.
  /// On a phone, the player hides the bars of the system, and it shows them again from edge to edge.
  ///
  /// The page can change its layout with the phone, for example from a column to a row. The new player with the same video
  /// object takes the full window, and the video continues.
  final ValueChanged<bool>? onFullScreenChanged;

  /// Shows the video in a small window above the other apps. Null: the device cannot do it, and the control does not show.
  final VoidCallback? onPictureInPicture;

  /// Called when the video starts to play.
  final VoidCallback? onPlay;

  /// Called when the video stops before its end: the user or the system paused it, a different item started, or the player got
  /// a new video.
  final VoidCallback? onPause;

  /// Called when the video comes to its end while it plays, also when the user moves it there.
  final VoidCallback? onEnded;

  /// Called when the video cannot play.
  final VoidCallback? onError;

  @override
  State<MonoVideoPlayer> createState() => _MonoVideoPlayerState();
}

/// The last options of the user for one video. The library of the app keeps them, thus the next player must show them.
class _Options {
  bool? isMuted;
  bool? captionsOn;
}

/// The video of a player: its state, its picture, and its full screen. A player owns it.
class _Stage {
  _Stage(_MonoVideoPlayerState this.owner) {
    session.addListener(() => owner?._onSession());
  }

  /// The player. Null: it went away.
  _MonoVideoPlayerState? owner;

  late final PlaybackSession session = PlaybackSession(onEvent: (event) => owner?._onEvent(event));

  /// The player goes to the full screen and back with this key. Thus its state, its focus, and the picture stay.
  final GlobalKey<VideoViewState> view = GlobalKey(debugLabel: 'video');

  /// The content of the full screen.
  final ValueNotifier<Widget> content = ValueNotifier(const SizedBox());

  /// The full screen, when it is open.
  _FullScreenRoute? route;

  /// The stages with a full screen. A stage stays here to the end of the frame that closes it, because the page can get its
  /// new layout in this frame.
  static final List<_Stage> _full = [];

  static _Stage? fullOf(MonoVideoPlayback? playback) =>
      playback == null ? null : _full.where((stage) => identical(stage.session.playback, playback)).firstOrNull;

  void open(_FullScreenRoute route) {
    this.route = route;
    if (!_full.contains(this)) _full.add(this);
  }

  /// The route goes away. A page that replaces it can show it for some more time, thus it must not have the picture.
  void close(Color ground) {
    route = null;
    content.value = ColoredBox(color: ground);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (route == null) _full.remove(this);
    });
  }

  /// The player goes away. A new player for the same video takes the full screen in the same frame. If there is none, the
  /// full screen closes, and [onClosed] is called.
  void leave({required VoidCallback onClosed}) {
    owner = null;
    if (!_full.contains(this)) return session.dispose();
    // The tree cannot change now.
    scheduleMicrotask(() {
      if (owner != null) return;
      _full.remove(this);
      final open = route;
      route = null;
      session.dispose();
      if (open == null) return;
      open.leave();
      onClosed();
    });
  }
}

class _MonoVideoPlayerState extends State<MonoVideoPlayer> with AutomaticKeepAliveClientMixin {
  static final Expando<_Options> _options = Expando('options of a video');

  /// Null only in the first frame of a player that takes the full screen of a different one.
  _Stage? _stage;
  late bool _captionsOn = widget.initialCaptions;
  late bool _isMuted = widget.initialMuted;

  /// A video that plays in a list continues when the user scrolls it away.
  @override
  bool get wantKeepAlive => _stage != null && (_stage!.session.isOn || _stage!.route != null);

  @override
  void initState() {
    super.initState();
    final full = _Stage.fullOf(widget.playback);
    if (full == null) return _begin();
    // The page has a new layout. The old player goes away at the end of this frame.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final isFree = full.owner == null && identical(full.session.playback, widget.playback);
      setState(() => isFree ? _takeOver(full) : _begin());
    });
  }

  void _begin() {
    _readOptions();
    final stage = _stage = _Stage(this);
    stage.session
      ..hasSound = !_isMuted
      ..givenDuration = widget.duration
      ..playback = widget.playback;
    updateKeepAlive();
  }

  void _takeOver(_Stage stage) {
    _readOptions();
    _stage = stage..owner = this;
    stage.session.givenDuration = widget.duration;
    updateKeepAlive();
  }

  /// The options of this video, and the options of the player when the video has none.
  void _readOptions() {
    final playback = widget.playback;
    if (playback == null) return;
    final options = _options[playback] ??= _Options();
    _isMuted = options.isMuted ??= _isMuted;
    if (_isMuted) playback.setMuted(true);
    if (!widget.hasCaptions) return;
    _captionsOn = options.captionsOn ??= _captionsOn;
    if (_captionsOn) playback.setCaptions(true);
  }

  @override
  void didUpdateWidget(MonoVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final playback = widget.playback;
    final isNew = !identical(oldWidget.playback, playback);
    final session = _stage?.session;
    if (session == null) return;
    if (isNew || widget.hasCaptions && !oldWidget.hasCaptions) _readOptions();
    session
      ..hasSound = !_isMuted
      ..playback = playback
      ..givenDuration = widget.duration;
    if (isNew) updateKeepAlive();
  }

  @override
  void dispose() {
    final onChanged = widget.onFullScreenChanged;
    _stage?.leave(
      onClosed: () {
        _showSystemBars(true);
        onChanged?.call(false);
      },
    );
    super.dispose();
  }

  void _onSession() => updateKeepAlive();

  void _onEvent(PlaybackEvent event) => switch (event) {
    PlaybackEvent.play => widget.onPlay,
    PlaybackEvent.pause => widget.onPause,
    PlaybackEvent.end => widget.onEnded,
    PlaybackEvent.failure => widget.onError,
  }?.call();

  void _mute(bool isMuted) {
    setState(() => _isMuted = isMuted);
    if (widget.playback case final playback?) {
      playback.setMuted(isMuted);
      _options[playback]?.isMuted = isMuted;
    }
    _stage?.session.hasSound = !isMuted;
    widget.onMutedChanged?.call(isMuted);
  }

  void _setCaptions(bool isOn) {
    setState(() => _captionsOn = isOn);
    if (widget.playback case final playback?) {
      playback.setCaptions(isOn);
      _options[playback]?.captionsOn = isOn;
    }
    widget.onCaptionsChanged?.call(isOn);
  }

  void _toggleFull() {
    final stage = _stage!;
    if (stage.route case final route?) return route.leave();
    final navigator = Navigator.of(context, rootNavigator: true);
    final focused = FocusManager.instance.primaryFocus;
    final route = _FullScreenRoute(
      content: stage.content,
      link: OpenerLink.of(context, to: navigator.context),
    );
    setState(() {
      stage
        ..open(route)
        ..content.value = _build(stage);
    });
    updateKeepAlive();
    _showSystemBars(false);
    widget.onFullScreenChanged?.call(true);
    unawaited(navigator.push(route));
    _keepFocus(focused);
    unawaited(
      route.popped.then((_) {
        if (stage.route == route) stage.owner?._onLeft(stage);
      }),
    );
  }

  /// The full screen closed. The picture comes back to the page.
  void _onLeft(_Stage stage) {
    final last = FocusManager.instance.primaryFocus;
    final ground = context.mono.color.mediaGround;
    setState(() => stage.close(ground));
    updateKeepAlive();
    _showSystemBars(true);
    widget.onFullScreenChanged?.call(false);
    _keepFocus(last);
  }

  /// The control with the focus goes with the player to the other route, and it keeps the focus.
  void _keepFocus(FocusNode? node) => SchedulerBinding.instance.addPostFrameCallback((_) {
    final view = _stage?.view.currentContext;
    final place = node?.context;
    if (!mounted || view == null) return;
    var isInside = false;
    if (place != null && place.mounted) place.visitAncestorElements((element) => !(isInside = element == view));
    if (isInside) node!.requestFocus();
    // Escape then closes the full screen.
    if (_stage!.route != null) _stage!.view.currentState!.takeFocus();
  });

  static void _showSystemBars(bool shows) {
    if (defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS) return;
    unawaited(SystemChrome.setEnabledSystemUIMode(shows ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky));
  }

  Widget _build(_Stage stage) => VideoView(
    key: stage.view,
    label: widget.label,
    session: stage.session,
    playback: widget.playback,
    poster: widget.poster,
    isMuted: _isMuted,
    onMuted: _mute,
    captionsOn: widget.hasCaptions ? _captionsOn : null,
    captionsLocale: widget.captionsLocale,
    onCaptions: _setCaptions,
    isFull: stage.route != null,
    onFull: Navigator.maybeOf(context, rootNavigator: true) == null ? null : _toggleFull,
    onFloat: widget.onPictureInPicture,
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final mono = context.mono;
    final stage = _stage;
    if (stage?.route != null) {
      // The route is not below this widget, thus it gets the new values after the frame.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && stage!.route != null) stage.content.value = _build(stage);
      });
    }
    return AspectRatio(
      aspectRatio: mono.ratio.wide,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(mono.radius.lg),
        child: stage == null || stage.route != null ? ColoredBox(color: mono.color.mediaGround) : _build(stage),
      ),
    );
  }
}

/// The full window with the player. It comes and goes with no motion, because the picture continues to move.
class _FullScreenRoute extends PageRoute<void> {
  _FullScreenRoute({required this.content, required this.link});

  final ValueListenable<Widget> content;
  final OpenerLink link;

  /// Closes the route, also when a different route is above it.
  void leave() {
    if (!isActive) return;
    isCurrent ? navigator!.pop() : navigator!.removeRoute(this);
  }

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      AnnotatedRegion<SystemUiOverlayStyle>(
        value: statusBarStyle(Brightness.dark),
        child: FollowOpener(
          link: link,
          child: ValueListenableBuilder(valueListenable: content, builder: (context, content, _) => content),
        ),
      );
}

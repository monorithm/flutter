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
/// gets. Give it 280 px or more. Its surface is dark in the two themes. When the video plays with sound, the item with sound that played before stops.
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

  /// True: the captions are on at the start.
  final bool initialCaptions;

  /// Called when the user sets the captions on or off. The app can keep the option.
  final ValueChanged<bool>? onCaptionsChanged;

  /// Called when the player goes to the full window and back. The app can then turn the phone, or change the window of a
  /// computer to the full screen: the SDK has no function for the second one. On a phone, the player hides the bars of the
  /// system, and it shows them again from edge to edge.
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

class _MonoVideoPlayerState extends State<MonoVideoPlayer> with AutomaticKeepAliveClientMixin {
  late final PlaybackSession _session = PlaybackSession(onEvent: _onEvent)
    ..givenDuration = widget.duration
    ..playback = widget.playback
    ..addListener(updateKeepAlive);

  /// The player goes to the full screen and back with this key. Thus its state, its focus, and the picture stay.
  final GlobalKey<VideoViewState> _view = GlobalKey(debugLabel: 'video');
  late final ValueNotifier<Widget> _content = ValueNotifier(const SizedBox());
  late bool _captionsOn = widget.initialCaptions;
  bool _isMuted = false;
  _FullScreenRoute? _route;

  /// A video that plays in a list continues when the user scrolls it away.
  @override
  bool get wantKeepAlive => _session.isOn || _route != null;

  @override
  void initState() {
    super.initState();
    _session;
    if (widget.hasCaptions && _captionsOn) widget.playback?.setCaptions(true);
  }

  @override
  void didUpdateWidget(MonoVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final playback = widget.playback;
    final isNew = !identical(oldWidget.playback, playback);
    if (isNew) {
      if (_isMuted) playback?.setMuted(true);
      _session.playback = playback;
      updateKeepAlive();
    }
    if (_captionsOn && widget.hasCaptions && (isNew || !oldWidget.hasCaptions)) playback?.setCaptions(true);
    _session.givenDuration = widget.duration;
  }

  @override
  void dispose() {
    final route = _route;
    _route = null;
    if (route != null) {
      _showSystemBars(true);
      // The tree cannot change now.
      scheduleMicrotask(route.leave);
    }
    _session.dispose();
    super.dispose();
  }

  void _onEvent(PlaybackEvent event) => switch (event) {
    PlaybackEvent.play => widget.onPlay,
    PlaybackEvent.pause => widget.onPause,
    PlaybackEvent.end => widget.onEnded,
    PlaybackEvent.failure => widget.onError,
  }?.call();

  void _mute(bool isMuted) {
    setState(() => _isMuted = isMuted);
    widget.playback?.setMuted(isMuted);
    _session.hasSound = !isMuted;
  }

  void _setCaptions(bool isOn) {
    setState(() => _captionsOn = isOn);
    widget.playback?.setCaptions(isOn);
    widget.onCaptionsChanged?.call(isOn);
  }

  Future<void> _toggleFull() async {
    if (_route case final route?) return route.leave();
    final navigator = Navigator.of(context, rootNavigator: true);
    final focused = FocusManager.instance.primaryFocus;
    final route = _FullScreenRoute(
      content: _content,
      link: OpenerLink.of(context, to: navigator.context),
    );
    setState(() {
      _route = route;
      _content.value = _build();
    });
    updateKeepAlive();
    _showSystemBars(false);
    widget.onFullScreenChanged?.call(true);
    unawaited(navigator.push(route));
    _keepFocus(focused);
    await route.popped;
    if (!mounted || _route != route) return;
    final last = FocusManager.instance.primaryFocus;
    setState(() => _route = null);
    updateKeepAlive();
    _showSystemBars(true);
    widget.onFullScreenChanged?.call(false);
    _keepFocus(last);
  }

  /// The control with the focus goes with the player to the other route, and it keeps the focus.
  void _keepFocus(FocusNode? node) => SchedulerBinding.instance.addPostFrameCallback((_) {
    final view = _view.currentContext;
    final place = node?.context;
    if (view == null) return;
    var isInside = false;
    if (place != null && place.mounted) place.visitAncestorElements((element) => !(isInside = element == view));
    if (isInside) node!.requestFocus();
    // Escape then closes the full screen.
    if (_route != null) _view.currentState!.takeFocus();
  });

  static void _showSystemBars(bool shows) {
    if (defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS) return;
    unawaited(SystemChrome.setEnabledSystemUIMode(shows ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky));
  }

  Widget _build() => VideoView(
    key: _view,
    label: widget.label,
    session: _session,
    playback: widget.playback,
    poster: widget.poster,
    isMuted: _isMuted,
    onMuted: _mute,
    captionsOn: widget.hasCaptions ? _captionsOn : null,
    captionsLocale: widget.captionsLocale,
    onCaptions: _setCaptions,
    isFull: _route != null,
    onFull: Navigator.maybeOf(context, rootNavigator: true) == null ? null : _toggleFull,
    onFloat: widget.onPictureInPicture,
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final mono = context.mono;
    final isFull = _route != null;
    if (isFull) {
      // The route is not below this widget, thus it gets the new values after the frame.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _route != null) _content.value = _build();
      });
    }
    return AspectRatio(
      aspectRatio: mono.ratio.wide,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(mono.radius.lg),
        child: isFull ? ColoredBox(color: mono.color.mediaGround) : _build(),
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

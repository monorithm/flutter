import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/cross_fade.dart';
import '../../base/directed_text.dart';
import '../../base/last_input.dart';
import '../../base/media_button.dart';
import '../../base/motion.dart';
import '../../base/playback.dart';
import '../../base/playback_session.dart';
import '../../base/scrubber.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import 'video_captions.dart';
import 'video_center.dart';
import 'video_timeline.dart';

/// The picture of a player with its controls. It fills its place, on the page and on the full screen.
class VideoView extends StatefulWidget {
  /// Shows the video of [session].
  const VideoView({
    super.key,
    required this.label,
    required this.session,
    required this.playback,
    required this.poster,
    required this.isMuted,
    required this.onMuted,
    required this.captionsOn,
    required this.captionsLocale,
    required this.onCaptions,
    required this.isFull,
    required this.onFull,
    required this.onFloat,
  });

  /// The name of the video.
  final String label;

  /// The state of the video.
  final PlaybackSession session;

  /// The video.
  final MonoVideoPlayback? playback;

  /// The picture before the first play.
  final ImageProvider? poster;

  /// True: there is no sound.
  final bool isMuted;

  /// Sets the sound.
  final ValueChanged<bool> onMuted;

  /// The state of the captions. Null: the video has none.
  final bool? captionsOn;

  /// The language of the captions.
  final Locale? captionsLocale;

  /// Sets the captions.
  final ValueChanged<bool> onCaptions;

  /// True on the full screen.
  final bool isFull;

  /// Opens and closes the full screen. Null: there is none.
  final VoidCallback? onFull;

  /// Shows the picture in picture. Null: there is none.
  final VoidCallback? onFloat;

  @override
  State<VideoView> createState() => VideoViewState();
}

/// The state of a [VideoView].
class VideoViewState extends State<VideoView> {
  final FocusNode _player = FocusNode(debugLabel: 'video player', skipTraversal: true);
  final FocusNode _bar = FocusNode(debugLabel: 'video controls', skipTraversal: true, canRequestFocus: false);
  final FocusNode _play = FocusNode(debugLabel: 'video play');
  final FocusNode _timeline = FocusNode(debugLabel: 'video timeline');
  final FocusNode _retry = FocusNode(debugLabel: 'video retry');
  final GlobalKey _spinner = GlobalKey(debugLabel: 'video spinner');

  /// The controls show for a short time after each action of the user.
  Timer? _rest;
  bool _isActive = false;

  /// The time below the pointer during a drag.
  Duration? _scrub;

  /// The last pointer was a finger or a pen. It has Pause at the center.
  bool _byFinger = false;

  /// The video showed a picture. Before it, the poster shows.
  bool _hasPicture = false;
  bool _wasOn = false;
  bool _wasFailed = false;

  PlaybackSession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    _wasOn = _session.isOn;
    _wasFailed = _session.isFailed;
    _look();
    _session.addListener(_onSession);
    LastInput.instance
      ..hold()
      ..addListener(_onInput);
  }

  @override
  void didUpdateWidget(VideoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.playback, widget.playback)) return;
    _scrub = null;
    _hasPicture = false;
    _wasOn = _session.isOn;
    _wasFailed = _session.isFailed;
    // The new video can be at a time after its start.
    _look();
  }

  @override
  void dispose() {
    _session.removeListener(_onSession);
    LastInput.instance
      ..removeListener(_onInput)
      ..release();
    _rest?.cancel();
    for (final node in [_player, _bar, _play, _timeline, _retry]) {
      node.dispose();
    }
    super.dispose();
  }

  /// Gives the player the focus, when no control in it has the focus. The keys then operate it.
  void takeFocus() {
    if (!_player.hasFocus) _player.requestFocus();
  }

  void _onInput() {
    if (_bar.hasFocus) setState(() {});
  }

  void _look() {
    if (_session.position > Duration.zero || _session.isOn && !_session.isWaiting) _hasPicture = true;
  }

  void _onSession() {
    final PlaybackSession(:isOn, :isFailed) = _session;
    // The time of the controls starts with the play.
    if (isOn && !_wasOn) _wake();
    if (isFailed != _wasFailed) {
      if (isFailed) {
        _scrub = null;
        announce(context, MonoLocalizations.of(context).videoPlayerFailed);
      }
      // The control with the focus goes away. The focus then goes to the control that replaces it.
      if (_player.hasFocus && !_player.hasPrimaryFocus || isFailed && _player.hasFocus) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted) (_session.isFailed ? _retry : _play).requestFocus();
        });
      }
    }
    _wasOn = isOn;
    _wasFailed = isFailed;
    setState(_look);
  }

  void _wake() {
    _rest?.cancel();
    _rest = Timer(context.mono.duration.controls, () => setState(() => _isActive = false));
    if (!_isActive) setState(() => _isActive = true);
  }

  void _sleep() {
    _rest?.cancel();
    if (_isActive) setState(() => _isActive = false);
  }

  // The actions.

  void _toggle() {
    _wake();
    _session.toggle();
  }

  void _press(VoidCallback action) {
    emitMoment(context, MonoMoment.press, source: 'video-player');
    action();
  }

  void _toggleSound() {
    final isMuted = widget.isMuted;
    emitMoment(context, MonoMoment.toggle, source: 'video-player', variant: isMuted ? 'on' : 'off');
    _wake();
    widget.onMuted(!isMuted);
  }

  void _toggleCaptions() {
    final isOn = widget.captionsOn!;
    emitMoment(context, MonoMoment.toggle, source: 'video-player', variant: isOn ? 'off' : 'on');
    _wake();
    widget.onCaptions(!isOn);
  }

  void _seek(Duration to) {
    _wake();
    _session.seek(to);
  }

  void _onTap(TapUpDetails details) {
    if (_session.isFailed) return;
    // The keys then operate this player.
    _player.requestFocus();
    if (!_byFinger) return _press(_toggle);
    _isActive ? _sleep() : _wake();
  }

  static final Map<PhysicalKeyboardKey, LogicalKeyboardKey> _letters = {
    PhysicalKeyboardKey.keyK: LogicalKeyboardKey.keyK,
    PhysicalKeyboardKey.keyM: LogicalKeyboardKey.keyM,
    PhysicalKeyboardKey.keyC: LogicalKeyboardKey.keyC,
    PhysicalKeyboardKey.keyF: LogicalKeyboardKey.keyF,
  };

  /// The key as a letter of the Latin alphabet. A keyboard of a different alphabet gives its own letter: the place of the key
  /// then gives the Latin letter.
  static LogicalKeyboardKey _letterOf(KeyEvent event) {
    final key = event.logicalKey;
    final isLatin = key.keyId < 0x80;
    return isLatin ? key : _letters[event.physicalKey] ?? key;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isMetaPressed) return KeyEventResult.ignored;
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = _letterOf(event);
    if (key == LogicalKeyboardKey.escape && widget.isFull) {
      if (event is KeyDownEvent) widget.onFull?.call();
      return KeyEventResult.handled;
    }
    if (_session.isFailed) {
      // Only the control that closes the full screen shows.
      if (key != LogicalKeyboardKey.keyF || !widget.isFull) return KeyEventResult.ignored;
      if (event is KeyDownEvent) _press(widget.onFull!);
      return KeyEventResult.handled;
    }
    // The timeline goes from left to right in each language, thus the right arrow key is always forward.
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowRight) {
      _seek(_session.position + (key == LogicalKeyboardKey.arrowRight ? Scrubber.step : -Scrubber.step));
      return KeyEventResult.handled;
    }
    final VoidCallback? action = switch (key) {
      // A button in the player takes its own Space key.
      LogicalKeyboardKey.space || LogicalKeyboardKey.keyK => () => _press(_toggle),
      LogicalKeyboardKey.keyM => _toggleSound,
      LogicalKeyboardKey.keyC when widget.captionsOn != null => _toggleCaptions,
      LogicalKeyboardKey.keyF when widget.onFull != null => () => _press(widget.onFull!),
      _ => null,
    };
    if (action == null) return KeyEventResult.ignored;
    if (event is KeyDownEvent) action();
    return KeyEventResult.handled;
  }

  bool get _showsControls =>
      !_session.isOn ||
      _isActive ||
      _scrub != null ||
      _bar.hasFocus && LastInput.isKey ||
      // A screen reader needs more time than the controls show.
      MediaQuery.accessibleNavigationOf(context);

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: widget.label,
    child: Focus(
      focusNode: _player,
      includeSemantics: false,
      onKeyEvent: _onKey,
      child: Listener(
        onPointerDown: (event) {
          final byFinger = switch (event.kind) {
            PointerDeviceKind.mouse || PointerDeviceKind.trackpad => false,
            _ => true,
          };
          if (byFinger != _byFinger) setState(() => _byFinger = byFinger);
          if (_isActive) _wake();
        },
        child: MouseRegion(
          cursor: _showsControls ? MouseCursor.defer : SystemMouseCursors.none,
          onHover: (event) {
            // A change of the cursor also sends this event, with no movement.
            if (event.delta != Offset.zero) _wake();
          },
          onExit: (_) => _sleep(),
          child: MonoTheme(
            brightness: Brightness.dark,
            child: LayoutBuilder(builder: (context, constraints) => _content(context, constraints.biggest)),
          ),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context, Size size) {
    final mono = context.mono;
    final words = MonoLocalizations.of(context);
    final session = _session;
    final picture = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapUp: _onTap,
      child: _picture(mono),
    );
    if (session.isFailed) {
      return Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(child: picture),
          _failure(context, words),
        ],
      );
    }
    final geometry = VideoPlayerGeometry(mono);
    final isCompact = size.width < geometry.compactBelowWidth;
    // The picture goes below the cutout and the bars of the system, and the controls do not.
    final insets = widget.isFull ? MediaQuery.paddingOf(context) : EdgeInsets.zero;
    final shows = _showsControls;
    final time = _TimeLayout.of(
      context,
      Size(size.width - insets.horizontal, size.height - insets.vertical),
      session.duration,
      controls: _controlCount(isCompact),
    );
    final barHeight =
        geometry.timelineHeight + geometry.barGap + time.above + _side(mono) + geometry.barPaddingEnd + insets.bottom;
    // A larger text needs more space. In a small player, the captions and the part at the center are one on the other.
    final isTight = size.width < geometry.compactBelowWidth * math.max(1, textFactorOf(context));
    // Some players also give the text of the start before the first play. It would be on the poster.
    final caption =
        (widget.captionsOn ?? false) &&
            (session.isOn || session.position > Duration.zero) &&
            !(isTight && session.isEnded)
        ? session.caption
        : '';
    // The controls that do not show stay in the semantics: most systems do not tell the app that a screen reader is on. An
    // action on a control shows them again.
    Widget fade(Widget child) => PointerGate(
      isOpen: shows,
      child: SmoothOpacity(
        opacity: shows ? 1 : 0,
        keepsSemantics: true,
        duration: reducedMotionOf(context) ? Duration.zero : null,
        child: child,
      ),
    );
    final hidesCenter = isTight && caption.isNotEmpty;
    final spinner = session.isWaiting ? VideoCenterSpinner(key: _spinner, label: words.videoPlayerLoading) : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        picture,
        Align(
          alignment: Alignment.bottomCenter,
          child: fade(
            _controls(
              context,
              words,
              isCompact: isCompact,
              insets: insets,
              time: time,
              height: barHeight,
              space: size.height,
            ),
          ),
        ),
        if (caption.isNotEmpty)
          IgnorePointer(
            child: VideoCaptions(
              text: caption,
              width: size.width,
              top: insets.top,
              below: shows ? barHeight : insets.bottom,
              locale: widget.captionsLocale,
              above: hidesCenter ? spinner : null,
            ),
          ),
        Positioned(
          left: insets.left,
          top: insets.top,
          right: insets.right,
          // The timeline is higher when the time is above the controls.
          bottom: isCompact || time.isAbove ? barHeight : insets.bottom,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: spinner != null
                  ? hidesCenter
                        ? const SizedBox.shrink()
                        : spinner
                  : session.isEnded
                  ? VideoReplay(label: words.videoPlayerReplay, onPressed: _pressCenter)
                  : (!session.isOn || _byFinger) && !hidesCenter
                  ? fade(VideoCenterButton(source: 'video-player', isPlaying: session.isOn, onPressed: _pressCenter))
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }

  void _pressCenter() {
    _player.requestFocus();
    _toggle();
  }

  Widget _picture(MonoTokens mono) {
    final playback = widget.playback;
    final poster = widget.poster;
    return ColoredBox(
      color: mono.color.mediaGround,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (playback != null)
            Center(
              child: AspectRatio(
                aspectRatio: pictureRatioOf(playback) ?? mono.ratio.wide,
                child: RepaintBoundary(child: playback.buildPicture(context)),
              ),
            ),
          if (poster != null && !_hasPicture)
            ColoredBox(
              color: mono.color.mediaGround,
              child: Image(
                image: poster,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.expand(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _failure(BuildContext context, MonoLocalizations words) {
    final mono = context.mono;
    final geometry = VideoPlayerGeometry(mono);
    final insets = widget.isFull ? MediaQuery.paddingOf(context) : EdgeInsets.zero;
    final onFull = widget.isFull ? widget.onFull : null;
    final exit = _side(mono) + geometry.barPaddingEnd;
    final message = Center(
      child: SingleChildScrollView(
        padding:
            EdgeInsets.all(geometry.failurePadding) +
            insets +
            EdgeInsets.symmetric(vertical: onFull == null ? 0 : exit),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: geometry.centerGap,
          children: [
            DirectedText(
              words.videoPlayerFailed,
              align: TextAlign.center,
              style: textStyleOf(context, MonoTextSize.caption, color: mono.color.mediaFg),
            ),
            MonoButton(
              size: MonoButtonSize.sm,
              focusNode: _retry,
              onPressed: _session.retry,
              child: Text(words.videoPlayerRetry),
            ),
          ],
        ),
      ),
    );
    return ColoredBox(
      color: mono.color.mediaGround,
      child: ColoredBox(
        color: mono.color.dangerSoft,
        child: Stack(
          fit: StackFit.expand,
          children: [
            message,
            // An iPhone has no Back button, thus the control of the full screen must show here too.
            if (onFull != null)
              Padding(
                padding:
                    insets +
                    EdgeInsets.fromLTRB(
                      geometry.barPaddingInline,
                      0,
                      geometry.barPaddingInline,
                      geometry.barPaddingEnd,
                    ),
                child: Align(
                  alignment: AlignmentDirectional.bottomEnd,
                  child: _button(
                    mono,
                    label: words.videoPlayerExitFull,
                    onPressed: onFull,
                    icon: const MonoIcon(MonoIcons.fullscreen),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// A control of the bar.
  Widget _button(
    MonoTokens mono, {
    required String label,
    required VoidCallback onPressed,
    required Widget icon,
    FocusNode? focusNode,
    bool? toggled,
    bool isSwitch = false,
  }) => MediaButton(
    source: 'video-player',
    look: MediaButtonLook.flat,
    size: _side(mono),
    iconSize: VideoPlayerGeometry(mono).controlIcon,
    label: label,
    focusNode: focusNode,
    toggled: toggled,
    // The sound and the captions emit their own moment.
    moment: isSwitch ? null : MonoMoment.press,
    onPressed: onPressed,
    icon: icon,
  );

  static double _side(MonoTokens mono) => math.max(VideoPlayerGeometry(mono).controlSize, mono.size.targetMin);

  int _controlCount(bool isCompact) => [
    true,
    true,
    widget.captionsOn != null,
    widget.onFloat != null && !isCompact,
    widget.onFull != null,
  ].where((shows) => shows).length;

  Widget _controls(
    BuildContext context,
    MonoLocalizations words, {
    required bool isCompact,
    required EdgeInsets insets,
    required _TimeLayout time,
    required double height,
    required double space,
  }) {
    final mono = context.mono;
    final geometry = VideoPlayerGeometry(mono);
    final session = _session;
    final duration = session.duration;
    final shown = _scrub ?? session.position;
    final formats = MonoFormats.of(context);
    final target = mono.size.targetMin;
    final aboveLine = target - geometry.timelineHeight - geometry.barGap;
    final isPlaying = session.isOn;
    final isEnded = session.isEnded;
    final length = duration?.inMicroseconds ?? 0;
    final timeText = _TimeText(layout: time, shown: shown, duration: duration);
    return Focus(
      focusNode: _bar,
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (_) => setState(() {}),
      child: Stack(
        children: [
          // The shade has its full strength behind the controls, and it fades above them.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [mono.color.mediaShade, mono.color.mediaShade, mono.color.mediaShade.withValues(alpha: 0)],
                    stops: [0, height / (height + geometry.barFade), 1],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              insets.left + geometry.barPaddingInline,
              // The target of the timeline goes above it, and the shade is smaller in a very small player.
              math.max(0, math.min(geometry.barFade - aboveLine, space - height - aboveLine)),
              insets.right + geometry.barPaddingInline,
              insets.bottom + geometry.barPaddingEnd,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Scrubber(
                  item: widget.playback,
                  label: words.videoPlayerSeek,
                  focusNode: _timeline,
                  position: shown,
                  duration: duration,
                  textOf: (time) =>
                      words.videoPlayerSeekValue(formats.clock(time), formats.clock(duration ?? Duration.zero)),
                  onSeek: _seek,
                  onScrub: (time) {
                    setState(() => _scrub = time);
                    _wake();
                  },
                  builder: (context, state) => SizedBox(
                    height: target,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: math.min(geometry.barGap, target - geometry.timelineHeight)),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: VideoTimeline(
                          played: state.place,
                          loaded: length > 0 ? (session.loaded.inMicroseconds / length).clamp(0, 1) : 0,
                          ring: state.ring,
                        ),
                      ),
                    ),
                  ),
                ),
                if (time.isAbove)
                  Padding(
                    padding: EdgeInsetsDirectional.only(start: geometry.timeInset, bottom: geometry.controlGap),
                    child: SizedBox(
                      height: time.above - geometry.controlGap,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: timeText,
                      ),
                    ),
                  ),
                Row(
                  spacing: geometry.controlGap,
                  children: [
                    _button(
                      mono,
                      label: isEnded
                          ? words.videoPlayerReplay
                          : isPlaying
                          ? words.videoPlayerPause
                          : words.videoPlayerPlay,
                      focusNode: _play,
                      onPressed: _toggle,
                      icon: IconSwap(
                        id: (isPlaying, isEnded),
                        icon: MonoIcon(
                          isEnded
                              ? MonoIcons.replay
                              : isPlaying
                              ? MonoIcons.pause
                              : MonoIcons.play,
                        ),
                      ),
                    ),
                    _button(
                      mono,
                      label: widget.isMuted ? words.videoPlayerUnmute : words.videoPlayerMute,
                      isSwitch: true,
                      onPressed: _toggleSound,
                      icon: IconSwap(
                        id: widget.isMuted,
                        icon: MonoIcon(widget.isMuted ? MonoIcons.mute : MonoIcons.volume),
                      ),
                    ),
                    Expanded(
                      child: time.isAbove
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: EdgeInsetsDirectional.only(start: geometry.timeInset),
                              child: Align(alignment: AlignmentDirectional.centerStart, child: timeText),
                            ),
                    ),
                    if (widget.captionsOn case final isOn?)
                      _button(
                        mono,
                        label: words.videoPlayerCaptions,
                        toggled: isOn,
                        isSwitch: true,
                        onPressed: _toggleCaptions,
                        icon: const MonoIcon(MonoIcons.captions),
                      ),
                    if (widget.onFloat case final onFloat? when !isCompact)
                      _button(
                        mono,
                        label: words.videoPlayerFloat,
                        onPressed: () {
                          _wake();
                          onFloat();
                        },
                        icon: const MonoIcon(MonoIcons.pip),
                      ),
                    if (widget.onFull case final onFull?)
                      _button(
                        mono,
                        label: widget.isFull ? words.videoPlayerExitFull : words.videoPlayerFull,
                        onPressed: () {
                          _wake();
                          onFull();
                        },
                        icon: const MonoIcon(MonoIcons.fullscreen),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lets no pointer through when it is not open. As a difference to [IgnorePointer], a screen reader can still press the controls.
class PointerGate extends SingleChildRenderObjectWidget {
  /// Opens or closes [child] for the pointers.
  const PointerGate({super.key, required this.isOpen, super.child});

  /// True: the pointers operate the child.
  final bool isOpen;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPointerGate(isOpen: isOpen);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) =>
      (renderObject as _RenderPointerGate).isOpen = isOpen;
}

class _RenderPointerGate extends RenderProxyBox {
  _RenderPointerGate({required this.isOpen});

  bool isOpen;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      isOpen && super.hitTest(result, position: position);
}

/// The place of the time and the length: on one line next to the controls, on two lines next to the controls, or above the
/// controls in a small player with a large text.
class _TimeLayout {
  const _TimeLayout._({required this.isAbove, required this.isWrapped, required this.above, required this.style});

  /// Finds the place in a player of the size [space].
  factory _TimeLayout.of(BuildContext context, Size space, Duration? duration, {required int controls}) {
    final mono = context.mono;
    final geometry = VideoPlayerGeometry(mono);
    final style = textStyleOf(context, MonoTextSize.caption, color: mono.color.mediaFg, code: true, tabular: true);
    // The current time is never longer than the length.
    final longest = MonoFormats.of(context).clock(duration ?? Duration.zero);
    Size sizeOf(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final size = painter.size;
      painter.dispose();
      return size;
    }

    final side = VideoViewState._side(mono);
    final full = space.width - 2 * geometry.barPaddingInline - geometry.timeInset;
    // The time is one more part in the row.
    final free = full - controls * side - controls * geometry.controlGap;
    final line = sizeOf(duration == null ? longest : '$longest / $longest');
    final half = sizeOf('/ $longest');
    final isWrapped = line.width > free;
    final isAbove = isWrapped && (half.width > free || 2 * half.height > side);
    // A small player has no space for two lines above the controls. A line that is too long then becomes smaller, and it
    // also leaves the space of one line of the captions.
    final caption = geometry.captionsCompactMaxLineHeight + 2 * (geometry.captionsPaddingBlock + geometry.captionsGap);
    final bar = geometry.timelineHeight + geometry.barGap + geometry.controlGap + side + geometry.barPaddingEnd;
    final height = math.min(
      line.height * math.min(1, full / line.width),
      math.max(geometry.timelineHeight, space.height - bar - caption),
    );
    return _TimeLayout._(
      isAbove: isAbove,
      isWrapped: isWrapped && !isAbove,
      above: isAbove ? height + geometry.controlGap : 0,
      style: style,
    );
  }

  final bool isAbove;
  final bool isWrapped;

  /// The height above the controls.
  final double above;
  final TextStyle style;
}

class _TimeText extends StatelessWidget {
  const _TimeText({required this.layout, required this.shown, required this.duration});

  final _TimeLayout layout;
  final Duration shown;
  final Duration? duration;

  @override
  Widget build(BuildContext context) {
    final formats = MonoFormats.of(context);
    // The time keeps its sequence in each language: the current time, then the length.
    final time = isolate(formats.clock(shown));
    return Text(
      duration == null ? time : '$time${layout.isWrapped ? '\n' : ' '}/ ${isolate(formats.clock(duration!))}',
      style: layout.style,
      textDirection: TextDirection.ltr,
      softWrap: false,
      semanticsLabel: duration == null ? null : '${formats.clock(shown)} / ${formats.clock(duration!)}',
    );
  }
}

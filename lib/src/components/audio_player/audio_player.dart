import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/cross_fade.dart';
import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/focus_ring.dart';
import '../../base/held_size.dart';
import '../../base/motion.dart';
import '../../base/playback.dart';
import '../../base/playback_session.dart';
import '../../base/press_scale.dart';
import '../../base/pressable.dart';
import '../../base/scrubber.dart';
import '../../base/spinner.dart';
import '../../base/text_style.dart';
import '../../base/touch_target.dart';
import '../../feedback/feedback.g.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'audio_waveform.dart';

export '../../base/playback.dart' show MonoPlayback, MonoPlaybackState;

/// A player of one sound item, for example a voice note: Play, the waveform, the time, and the speed on one line.
///
/// The app gives the sound in a [MonoPlayback]. One item plays at a time: when an item starts, the item that played before
/// stops and keeps its time.
///
/// ```dart
/// MonoAudioPlayer(
///   label: 'Voice note, 12 May',
///   playback: voiceNote,
///   duration: const Duration(seconds: 42),
///   peaks: peaks,
/// )
/// ```
class MonoAudioPlayer extends StatefulWidget {
  /// Makes a player for the item [label].
  const MonoAudioPlayer({
    super.key,
    required this.label,
    required this.playback,
    this.duration,
    this.peaks,
    this.onPlay,
    this.onPause,
    this.onEnded,
    this.onError,
  });

  /// The name of the item for a screen reader, for example "Voice note, 12 May".
  final String label;

  /// The sound of the app. Null: the app does not have it now, for example because it asks for the address. A press on Play then
  /// waits for it. A new object is a new item: it starts at its beginning, and it does not play. Two players with the same object
  /// play and stop together, for example the one of a list and the one of a page.
  final MonoPlayback? playback;

  /// The length of the item. Give it when the app knows it: the time then shows before the item loads, and all the waveforms of
  /// a list have the same width.
  final Duration? duration;

  /// The peaks of the sound from 0 to 1, in any number. Give the same list at each build: the player then reads it one time.
  /// With no peaks, a line shows.
  final List<double>? peaks;

  /// Called when the item starts to play.
  final VoidCallback? onPlay;

  /// Called when the item stops before its end: the user or the system paused it, a different item started, or the player got a
  /// new item.
  final VoidCallback? onPause;

  /// Called when the item comes to its end while it plays, also when the user moves it there.
  final VoidCallback? onEnded;

  /// Called when the item cannot play.
  final VoidCallback? onError;

  /// The speeds, in their sequence.
  static const List<double> speeds = [1, 1.5, 2];

  @override
  State<MonoAudioPlayer> createState() => _MonoAudioPlayerState();
}

class _MonoAudioPlayerState extends State<MonoAudioPlayer> with AutomaticKeepAliveClientMixin {
  late final PlaybackSession _session = PlaybackSession(returnsToStart: true, onEvent: _onEvent)
    ..givenDuration = widget.duration
    ..playback = widget.playback
    ..addListener(_onChange);
  final FocusNode _play = FocusNode(debugLabel: 'audio play');
  final FocusNode _wave = FocusNode(debugLabel: 'audio waveform');
  final FocusNode _speed = FocusNode(debugLabel: 'audio speed');
  late List<double> _bars = barsOf(widget.peaks ?? const []);

  // The time below the pointer during a drag.
  Duration? _scrub;

  // The spinner shows. It has a delay, thus a short wait changes nothing.
  bool _spins = false;

  // The time that the player has space for. For one item, this space does not become smaller.
  Duration _longest = Duration.zero;

  /// An item that plays in a list continues when the user scrolls it away.
  @override
  bool get wantKeepAlive => _session.isOn;

  @override
  void initState() {
    super.initState();
    _session;
  }

  @override
  void didUpdateWidget(MonoAudioPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.peaks, widget.peaks)) _bars = barsOf(widget.peaks ?? const []);
    if (!identical(oldWidget.playback, widget.playback)) {
      _scrub = null;
      if (oldWidget.playback != null) _longest = Duration.zero;
      _session.playback = widget.playback;
      updateKeepAlive();
    }
    _session.givenDuration = widget.duration;
    _spins = _spins && _waits;
  }

  @override
  void dispose() {
    _session.dispose();
    _play.dispose();
    _wave.dispose();
    _speed.dispose();
    super.dispose();
  }

  bool get _waits => _session.isWaiting || _session.isLearning;

  void _onChange() {
    setState(() => _spins = _spins && _waits);
    updateKeepAlive();
  }

  void _onEvent(PlaybackEvent event) {
    switch (event) {
      case PlaybackEvent.play:
        widget.onPlay?.call();
      case PlaybackEvent.pause:
        widget.onPause?.call();
      case PlaybackEvent.end:
        widget.onEnded?.call();
      case PlaybackEvent.failure:
        _scrub = null;
        // The waveform and the speed go away.
        if (_wave.hasFocus || _speed.hasFocus) _play.requestFocus();
        announce(context, MonoLocalizations.of(context).audioPlayerFailed);
        widget.onError?.call();
    }
  }

  void _nextSpeed() {
    const speeds = MonoAudioPlayer.speeds;
    _session.speed = speeds[(speeds.indexOf(_session.speed) + 1) % speeds.length];
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final mono = context.mono;
    final color = mono.color;
    final geometry = AudioPlayerGeometry(mono);
    final words = MonoLocalizations.of(context);
    final isFailed = _session.isFailed;
    final corners = BorderRadius.circular(mono.radius.lg);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isFailed ? color.dangerSoft : color.raised,
          borderRadius: corners,
          border: Border.all(
            color: isFailed ? color.lineSubtle.withValues(alpha: 0) : color.lineSubtle,
            width: geometry.containerRing,
          ),
        ),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            geometry.containerPaddingStart,
            geometry.containerPaddingBlock,
            geometry.containerPaddingEnd,
            geometry.containerPaddingBlock,
          ),
          child: Row(
            spacing: geometry.containerGap,
            children: [
              _PlayButton(
                focusNode: _play,
                action: isFailed
                    ? _Action.retry
                    : _session.isOn
                    ? _Action.pause
                    : _Action.play,
                waits: _waits,
                spins: _spins,
                onSpin: () => setState(() => _spins = true),
                onPressed: isFailed ? _session.retry : _session.toggle,
              ),
              Expanded(child: _content(context, words)),
            ],
          ),
        ),
      ),
    );
  }

  /// The timeline, or the problem. The box has space for the two, thus a failure moves nothing.
  Widget _content(BuildContext context, MonoLocalizations words) {
    final problem = DirectedText(
      words.audioPlayerFailed,
      style: textStyleOf(context, MonoTextSize.small, color: context.mono.color.dangerText),
    );
    final isFailed = _session.isFailed;
    return HeldSize(
      alignment: AlignmentDirectional.centerStart,
      others: [
        if (isFailed)
          _row(
            context,
            wave: SizedBox(height: context.mono.size.targetMin, width: double.infinity),
            speed: TouchTarget(child: _SpeedLook(speed: _speedText(context), state: null)),
          )
        else
          problem,
      ],
      child: isFailed ? problem : _timeline(context, words),
    );
  }

  Widget _timeline(BuildContext context, MonoLocalizations words) {
    final mono = context.mono;
    final formats = MonoFormats.of(context);
    final duration = _session.duration;
    return _row(
      context,
      wave: Scrubber(
        item: widget.playback,
        label: words.audioPlayerSeek,
        focusNode: _wave,
        position: _scrub ?? _session.position,
        duration: duration,
        textOf: (time) => duration == null
            ? formats.clock(time)
            : words.audioPlayerSeekValue(formats.clock(time), formats.clock(duration)),
        onSeek: _session.seek,
        onScrub: (time) => setState(() => _scrub = time),
        builder: (context, state) => FocusRing(
          show: state.ring,
          radius: mono.radius.sm,
          child: AudioWaveform(bars: _bars, place: state.place, isQuiet: _spins),
        ),
      ),
      speed: Pressable(
        source: 'audio-player',
        moment: MonoMoment.select,
        focusNode: _speed,
        label: words.audioPlayerSpeed(_speedText(context)),
        onPressed: _nextSpeed,
        builder: (context, state) => _SpeedLook(speed: _speedText(context), state: state),
      ),
    );
  }

  String _speedText(BuildContext context) => '${MonoFormats.of(context).number(_session.speed)}\u00d7';

  /// The waveform, the time, and the speed. In a small player with a large text, the time and the speed go to a second line, and
  /// then the speed goes below the time.
  Widget _row(BuildContext context, {required Widget wave, required Widget speed}) {
    final mono = context.mono;
    final geometry = AudioPlayerGeometry(mono);
    final formats = MonoFormats.of(context);
    final style = textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted, code: true, tabular: true);
    Widget text(String text) => Text(text, style: style, textDirection: TextDirection.ltr, softWrap: false);
    final duration = _session.duration;
    final shown = _scrub ?? _session.position;
    final hasStarted = _scrub != null || _session.isOn || _session.hasStarted || shown > Duration.zero;
    // The space of the longest time, thus a change of the time does not move the other parts. With no length, it is the space of
    // 10 minutes.
    for (final time in [shown, duration ?? const Duration(minutes: 10)]) {
      if (time > _longest) _longest = time;
    }
    return FitRow(
      gap: geometry.containerGap,
      minTextWidth: mono.size.targetMin,
      // The waveform fills its place, thus it has no own width.
      textNeedsThird: true,
      endAlignment: AlignmentDirectional.centerEnd,
      text: wave,
      end: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: geometry.containerGap,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: MediaQuery.textScalerOf(context).scale(geometry.timeMinWidth)),
            child: HeldSize(
              alignment: AlignmentDirectional.centerStart,
              others: [text(formats.clock(_longest))],
              child: text(
                hasStarted
                    ? formats.clock(shown)
                    : duration == null
                    ? ''
                    : formats.clock(duration),
              ),
            ),
          ),
          speed,
        ],
      ),
    );
  }
}

enum _Action { play, pause, retry }

/// The round control. It is the same control in each state, thus it keeps the focus.
class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.focusNode,
    required this.action,
    required this.waits,
    required this.spins,
    required this.onSpin,
    required this.onPressed,
  });

  final FocusNode focusNode;
  final _Action action;
  final bool waits;
  final bool spins;
  final VoidCallback onSpin;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = AudioPlayerGeometry(mono);
    final words = MonoLocalizations.of(context);
    final label = switch (action) {
      _Action.play => words.audioPlayerPlay,
      _Action.pause => words.audioPlayerPause,
      _Action.retry => words.audioPlayerRetry,
    };
    final side = geometry.playSize > mono.size.targetMin ? geometry.playSize : mono.size.targetMin;
    final isRetry = action == _Action.retry;
    return Pressable(
      source: 'audio-player',
      focusNode: focusNode,
      label: label,
      tip: label,
      value: spins ? words.audioPlayerLoading : null,
      onPressed: onPressed,
      builder: (context, state) {
        final isLit = state.hovered || state.pressed;
        return FocusRing(
          show: state.ring,
          radius: side / 2,
          child: PressScale(
            pressed: state.pressed,
            scale: mono.scale.pressIcon,
            child: SmoothBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isRetry
                    ? (isLit ? color.dangerSoft : color.dangerSoft.withValues(alpha: 0))
                    : spins
                    ? (isLit ? color.pressed : color.selected)
                    : (isLit ? color.primaryHover : color.primary),
                border: Border.all(
                  color: isRetry ? color.danger : color.danger.withValues(alpha: 0),
                  width: geometry.containerRing,
                ),
              ),
              child: SizedBox.square(
                dimension: side,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(
                      opacity: spins ? 0 : 1,
                      child: DefaultTextStyle.merge(
                        style: TextStyle(color: isRetry ? color.dangerText : color.primaryFg),
                        child: IconSize(
                          size: geometry.playIcon,
                          child: IconSwap(
                            id: action,
                            icon: MonoIcon(switch (action) {
                              _Action.play => MonoIcons.playFilled,
                              _Action.pause => MonoIcons.pause,
                              _Action.retry => MonoIcons.retry,
                            }),
                          ),
                        ),
                      ),
                    ),
                    if (waits) Spinner(color: color.fgStrong, onShown: onSpin),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The look of the speed.
class _SpeedLook extends StatelessWidget {
  const _SpeedLook({required this.speed, required this.state});

  final String speed;
  final PressState? state;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = AudioPlayerGeometry(mono);
    final PressState(:pressed, :hovered, :ring) = state ?? const PressState();
    return FocusRing(
      show: ring,
      radius: mono.radius.md,
      child: PressScale(
        pressed: pressed,
        scale: mono.scale.pressIcon,
        child: SmoothBox(
          decoration: BoxDecoration(
            color: hovered || pressed ? mono.color.pressed : mono.color.selected,
            borderRadius: BorderRadius.circular(mono.radius.md),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: mono.size.controlSm,
              minWidth: MediaQuery.textScalerOf(context).scale(geometry.speedMinWidth),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: geometry.speedPadding),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                // The number comes before its sign in each language.
                child: Text(
                  speed,
                  textDirection: TextDirection.ltr,
                  softWrap: false,
                  style: textStyleOf(
                    context,
                    MonoTextSize.caption,
                    color: mono.color.fgStrong,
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

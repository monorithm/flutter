import 'package:flutter/widgets.dart';

import '../../base/playback.dart';
import '../../base/cross_fade.dart';
import '../../base/motion.dart';
import '../../base/press_scale.dart';
import '../../base/pressable.dart';
import '../../base/spinner.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The ratio of the picture of [playback], or null when the library does not know it. Some libraries then give 0 or a value
/// that is not a number.
double? pictureRatioOf(MonoVideoPlayback playback) {
  final ratio = playback.aspectRatio;
  return ratio != null && ratio.isFinite && ratio > 0 ? ratio : null;
}

/// The large round button at the center of a picture. It is a second target for a pointer: the keyboard and a screen reader use
/// the control in the bar.
class VideoCenterButton extends StatelessWidget {
  /// Makes the button for the video that plays or not.
  const VideoCenterButton({super.key, required this.source, required this.isPlaying, required this.onPressed});

  /// The id of the contract of the component.
  final String source;

  /// True shows Pause.
  final bool isPlaying;

  /// The action.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = VideoPlayerGeometry(mono);
    return ExcludeSemantics(
      child: Pressable(
        source: source,
        canRequestFocus: false,
        focusOnPress: false,
        target: false,
        onPressed: onPressed,
        builder: (context, state) => PressScale(
          pressed: state.pressed,
          scale: mono.scale.pressIcon,
          child: MediaCircle(
            fill: state.hovered || state.pressed ? mono.color.mediaShade : mono.color.mediaScrim,
            child: DefaultTextStyle.merge(
              style: TextStyle(color: mono.color.mediaFg),
              child: IconSize(
                size: geometry.centerIcon,
                child: IconSwap(id: isPlaying, icon: MonoIcon(isPlaying ? MonoIcons.pause : MonoIcons.playFilled)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The dark circle at the center of a picture, for an icon or for the spinner.
class MediaCircle extends StatelessWidget {
  /// Shows [child] in a circle of the color [fill].
  const MediaCircle({super.key, required this.fill, required this.child});

  /// The color.
  final Color fill;

  /// The icon or the spinner.
  final Widget child;

  @override
  Widget build(BuildContext context) => SmoothBox(
    decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
    child: SizedBox.square(
      dimension: VideoPlayerGeometry(context.mono).centerSize,
      child: Center(child: child),
    ),
  );
}

/// The spinner on its dark circle. The two show after the delay of the spinner, thus a short wait changes nothing.
class VideoCenterSpinner extends StatefulWidget {
  /// Shows the spinner, with [label] for a screen reader.
  const VideoCenterSpinner({super.key, required this.label});

  /// The activity.
  final String label;

  @override
  State<VideoCenterSpinner> createState() => _VideoCenterSpinnerState();
}

class _VideoCenterSpinnerState extends State<VideoCenterSpinner> {
  bool _shows = false;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return IgnorePointer(
      child: Semantics(
        container: true,
        liveRegion: true,
        label: _shows ? widget.label : '',
        child: MediaCircle(
          fill: mono.color.mediaScrim.withValues(alpha: _shows ? mono.color.mediaScrim.a : 0),
          child: Spinner(
            size: VideoPlayerGeometry(mono).centerSpinner,
            color: mono.color.mediaFg,
            onShown: () => setState(() => _shows = true),
          ),
        ),
      ),
    );
  }
}

/// Replay, at the end of a video. It is a second target for a pointer, as [VideoCenterButton].
class VideoReplay extends StatelessWidget {
  /// Makes the button with the name [label].
  const VideoReplay({super.key, required this.label, required this.onPressed});

  /// The name.
  final String label;

  /// The action.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = VideoPlayerGeometry(mono);
    return ExcludeSemantics(
      child: Pressable(
        source: 'video-player',
        canRequestFocus: false,
        focusOnPress: false,
        onPressed: onPressed,
        builder: (context, state) => PressScale(
          pressed: state.pressed,
          scale: mono.scale.pressIcon,
          child: SmoothBox(
            decoration: BoxDecoration(
              color: state.hovered || state.pressed ? mono.color.mediaShade : mono.color.mediaScrim,
              borderRadius: BorderRadius.circular(mono.radius.md),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: mono.size.controlSm),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: geometry.replayPadding),
                child: DefaultTextStyle.merge(
                  style: textStyleOf(
                    context,
                    MonoTextSize.small,
                    color: mono.color.mediaFg,
                    weight: mono.fontWeight.strong,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: geometry.replayGap,
                    children: [
                      IconSize(size: geometry.replayIcon, child: const MonoIcon(MonoIcons.replay)),
                      Text(label, softWrap: false),
                    ],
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

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The text of the captions on a dark panel. The panel is above [below], and a panel that is higher than its place starts at
/// the top edge and goes over the controls. Thus its first line always shows.
class VideoCaptions extends StatelessWidget {
  /// Shows [text] in a player with the width [width].
  const VideoCaptions({
    super.key,
    required this.text,
    required this.width,
    required this.top,
    required this.below,
    this.locale,
  });

  /// The text. In a small player, its lines become one text, because each one would wrap.
  final String text;

  /// The width of the player.
  final double width;

  /// The space at the top edge that the system uses.
  final double top;

  /// The height of the controls, or 0 when they do not show.
  final double below;

  /// The language of the text.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = VideoPlayerGeometry(mono);
    final isCompact = width < geometry.compactBelowWidth;
    final scaler = MediaQuery.textScalerOf(context);
    // The text follows the text size of the user, and it stops at a maximum that grows with the width of the player.
    final largest = math.max(
      geometry.captionsCompactMaxSize,
      width * geometry.captionsCompactMaxSize / geometry.compactBelowWidth,
    );
    final size = math.min(scaler.scale(geometry.captionsSize), largest);
    final ratio = geometry.captionsCompactMaxLineHeight / geometry.captionsCompactMaxSize;
    final line = math.min(
      geometry.captionsLineHeight * scaler.scale(geometry.captionsSize) / geometry.captionsSize,
      size * ratio,
    );
    return CustomSingleChildLayout(
      delegate: _Place(top: top + geometry.captionsGap, below: below + geometry.captionsGap),
      child: DecoratedBox(
        decoration: BoxDecoration(color: mono.color.mediaCaption, borderRadius: BorderRadius.circular(mono.radius.sm)),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: geometry.captionsPaddingInline,
            vertical: geometry.captionsPaddingBlock,
          ),
          child: DirectedText(
            isCompact ? text.replaceAll(RegExp(r'\s*\n\s*'), ' ') : text,
            align: TextAlign.center,
            locale: locale,
            textScaler: TextScaler.noScaling,
            style: textStyleOf(
              context,
              MonoTextSize.body,
              color: mono.color.mediaFg,
              locale: locale,
            ).copyWith(fontSize: size, height: line / size),
          ),
        ),
      ),
    );
  }
}

class _Place extends SingleChildLayoutDelegate {
  const _Place({required this.top, required this.below});

  final double top;
  final double below;

  static const double _part = 0.8;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: constraints.maxWidth * _part);

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset((size.width - childSize.width) / 2, math.max(top, size.height - below - childSize.height));

  @override
  bool shouldRelayout(_Place oldDelegate) => oldDelegate.top != top || oldDelegate.below != below;
}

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
    this.above,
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

  /// A part at the center of the free space above the panel, for example the spinner. It becomes smaller in a small space.
  /// With less than half of its height, it takes the place of the panel, because the user must know that the video waits.
  final Widget? above;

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
    return CustomMultiChildLayout(
      delegate: _Place(
        top: top + geometry.captionsGap,
        below: below + geometry.captionsGap,
        gap: geometry.captionsGap,
        least: geometry.centerSize / 2,
      ),
      children: [
        if (above case final above?)
          LayoutId(
            id: _Part.above,
            child: FittedBox(fit: BoxFit.scaleDown, child: above),
          ),
        LayoutId(
          id: _Part.panel,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: mono.color.mediaCaption,
              borderRadius: BorderRadius.circular(mono.radius.sm),
            ),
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
        ),
      ],
    );
  }
}

enum _Part { above, panel }

class _Place extends MultiChildLayoutDelegate {
  _Place({required this.top, required this.below, required this.gap, required this.least});

  final double top;
  final double below;
  final double gap;

  /// The smallest height of the part above the panel.
  final double least;

  static const double _part = 0.8;

  @override
  void performLayout(Size size) {
    final panel = layoutChild(_Part.panel, BoxConstraints(maxWidth: size.width * _part));
    final start = math.max(top, size.height - below - panel.height);
    final space = start - gap - top;
    final hasPanel = !hasChild(_Part.above) || space >= least;
    // Out of the player, a panel does not show, and a screen reader does not find it.
    positionChild(
      _Part.panel,
      Offset((size.width - panel.width) / 2, hasPanel ? start : -2 * size.height - panel.height),
    );
    if (!hasChild(_Part.above)) return;
    final free = hasPanel ? space : math.max(0.0, size.height - below - top);
    final above = layoutChild(_Part.above, BoxConstraints.loose(Size(size.width, free)));
    positionChild(_Part.above, Offset((size.width - above.width) / 2, top + (free - above.height) / 2));
  }

  @override
  bool shouldRelayout(_Place oldDelegate) =>
      oldDelegate.top != top || oldDelegate.below != below || oldDelegate.gap != gap || oldDelegate.least != least;
}

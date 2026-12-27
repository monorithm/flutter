import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The text of the captions on a dark panel. [CenterAndCaptions] gives the panel its place.
class VideoCaptions extends StatelessWidget {
  /// Shows [text] in a player with the width [width].
  const VideoCaptions({super.key, required this.text, required this.width, this.locale});

  /// The text. In a small player, its lines become one text, because each one would wrap.
  final String text;

  /// The width of the player.
  final double width;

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
    return DecoratedBox(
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
    );
  }
}

/// The part at the center of the picture, and the panel of the captions. The part never covers the text.
///
/// The panel is above the controls. A panel that is higher than its place starts at the top edge and goes over the controls,
/// thus its first line always shows.
class CenterAndCaptions extends StatelessWidget {
  /// Gives [center] and [captions] their places.
  const CenterAndCaptions({
    super.key,
    required this.center,
    required this.canMove,
    required this.captions,
    required this.around,
    required this.below,
  });

  /// The button, the spinner, or Replay. Null: there is none.
  final Widget? center;

  /// What [center] does when it would cover the panel. False: it goes away. True: it goes to the free place above the panel.
  /// When this place has less than half of the height of the part, the panel goes away, because the user must know that the
  /// video waits.
  final bool canMove;

  /// The panel. Null: there is no text.
  final Widget? captions;

  /// The space around the place of [center]: the space that the system uses, and the controls when they are below it.
  final EdgeInsets around;

  /// The space below the panel: the controls, or only the space that the system uses when the controls do not show.
  final double below;

  @override
  Widget build(BuildContext context) {
    final geometry = VideoPlayerGeometry(context.mono);
    return CustomMultiChildLayout(
      delegate: _Places(
        around: around,
        below: below,
        gap: geometry.captionsGap,
        height: geometry.centerSize,
        canMove: canMove,
      ),
      children: [
        if (captions case final captions?)
          LayoutId(
            id: _Part.captions,
            child: IgnorePointer(child: captions),
          ),
        if (center case final center?)
          LayoutId(
            id: _Part.center,
            child: FittedBox(fit: BoxFit.scaleDown, child: center),
          ),
      ],
    );
  }
}

enum _Part { captions, center }

class _Places extends MultiChildLayoutDelegate {
  _Places({required this.around, required this.below, required this.gap, required this.height, required this.canMove});

  final EdgeInsets around;
  final double below;
  final double gap;

  /// The height of the part at the center.
  final double height;
  final bool canMove;

  /// The largest part of the width for the panel.
  static const double _widest = 0.8;

  @override
  void performLayout(Size size) {
    final middle = Rect.fromLTRB(
      around.left,
      around.top,
      math.max(around.left, size.width - around.right),
      math.max(around.top, size.height - around.bottom),
    );
    // Out of the player, a part does not show, and a screen reader does not find it.
    Offset outside(Size part) => Offset(0, -2 * size.height - part.height);
    Rect? place = middle;
    if (hasChild(_Part.captions)) {
      final panel = layoutChild(_Part.captions, BoxConstraints(maxWidth: size.width * _widest));
      final top = around.top + gap;
      final start = math.max(top, size.height - below - gap - panel.height);
      final isCovered = hasChild(_Part.center) && middle.center.dy + math.min(height, middle.height) / 2 > start;
      final free = start - gap - top;
      final showsPanel = !isCovered || !canMove || free >= height / 2;
      positionChild(_Part.captions, showsPanel ? Offset((size.width - panel.width) / 2, start) : outside(panel));
      if (isCovered && showsPanel) place = canMove ? Rect.fromLTRB(middle.left, top, middle.right, top + free) : null;
    }
    if (!hasChild(_Part.center)) return;
    final center = layoutChild(_Part.center, BoxConstraints.loose((place ?? middle).size));
    positionChild(_Part.center, place == null ? outside(center) : place.center - center.center(Offset.zero));
  }

  @override
  bool shouldRelayout(_Places oldDelegate) =>
      oldDelegate.around != around ||
      oldDelegate.below != below ||
      oldDelegate.gap != gap ||
      oldDelegate.height != height ||
      oldDelegate.canMove != canMove;
}

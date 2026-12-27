import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/text_style.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The height of one line of [size] with the text size and the text spacing of the user.
double lineOf(BuildContext context, MonoTextSize size) => lineHeightOf(context, textStyleOf(context, size));

/// The smallest height of the information on a picture: one line and the space below it.
double leastInformation(BuildContext context) =>
    lineOf(context, MonoTextSize.small) + FeedVideoGeometry(context.mono).informationOffset;

/// The soft edge above the information in a place of the height [height]. When the space is low, the text gets it first.
double softEdge(double height, {required double fade, required double least}) => (height - least).clamp(0, fade);

/// A shade behind the parts at one edge of a picture. It has its full strength behind them, and it fades at its other edge.
class EdgeShade extends CustomPainter {
  /// Paints [color] with a soft edge of [fade] px. [below] is the part of the shade that is out of the widget, at the bottom.
  const EdgeShade({required this.color, required this.fade, this.below = 0, required this.fadesUp});

  /// The color at the full strength.
  final Color color;

  /// The height of the soft edge.
  final double fade;

  /// The part below the widget.
  final double below;

  /// True: the soft edge is at the top.
  final bool fadesUp;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & Size(size.width, size.height + below);
    if (rect.isEmpty) return;
    final soft = (fade / rect.height).clamp(0.0, 1.0);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: fadesUp ? Alignment.topCenter : Alignment.bottomCenter,
          end: fadesUp ? Alignment.bottomCenter : Alignment.topCenter,
          colors: [color.withValues(alpha: 0), color, color],
          stops: [0, soft, 1],
        ).createShader(rect),
    );
  }

  /// A press goes to the picture.
  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(EdgeShade oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.fade != fade ||
      oldDelegate.below != below ||
      oldDelegate.fadesUp != fadesUp;
}

/// The dark cloud behind the actions on the picture: a soft edge and no box.
class ActionsShade extends CustomPainter {
  /// Paints the cloud in [color].
  const ActionsShade({required this.color, required this.spread, required this.blur});

  /// The color.
  final Color color;

  /// The distance around the actions.
  final double spread;

  /// The size of the soft edge.
  final double blur;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = (Offset.zero & size).inflate(spread);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.shortestSide / 2)),
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
    );
  }

  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(ActionsShade oldDelegate) =>
      oldDelegate.color != color || oldDelegate.spread != spread || oldDelegate.blur != blur;
}

/// Cuts the actions at the top of their place only. The focus ring has space at the other edges.
class RailClipper extends CustomClipper<Rect> {
  /// Makes the clip.
  const RailClipper();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-size.width, 0, 2 * size.width, size.height + size.width);

  @override
  bool shouldReclip(RailClipper oldClipper) => false;
}

/// The distance from the top edge of a picture to its actions: they end [offset] before its bottom edge. The actions of a low
/// picture are higher than this space, and then they start at the top edge.
double _actionsTop(double picture, double actions, double offset) => math.max(0, picture - offset - actions);

/// A picture and its actions next to it, in a page.
class PictureAndActions extends Row {
  /// Shows the picture and the actions, the two [children].
  const PictureAndActions({super.key, required this.offset, required super.children})
    : super(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start);

  /// The space below the actions.
  final double offset;

  @override
  RenderFlex createRenderObject(BuildContext context) =>
      _RenderPictureAndActions(textDirection: getEffectiveTextDirection(context), offset: offset);

  @override
  void updateRenderObject(BuildContext context, RenderFlex renderObject) {
    super.updateRenderObject(context, renderObject);
    (renderObject as _RenderPictureAndActions).offset = offset;
  }
}

class _RenderPictureAndActions extends RenderFlex {
  _RenderPictureAndActions({required super.textDirection, required this._offset})
    : super(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start);

  double _offset;

  set offset(double value) {
    if (value == _offset) return;
    _offset = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();
    final actions = lastChild!;
    final place = actions.parentData! as FlexParentData;
    place.offset = Offset(place.offset.dx, _actionsTop(firstChild!.size.height, actions.size.height, _offset));
  }
}

/// The place of the actions next to a picture in the middle of a feed. When they are higher than the feed, they scroll.
class ActionsPlace extends SingleChildLayoutDelegate {
  /// The actions start at the start side.
  const ActionsPlace({required this.pictureHeight, required this.offset, required this.isRtl});

  /// The height of the picture.
  final double pictureHeight;

  /// The space below the actions.
  final double offset;

  /// True in a right-to-left layout.
  final bool isRtl;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final top = (size.height - pictureHeight) / 2 + _actionsTop(pictureHeight, childSize.height, offset);
    // Near the bottom edge of the feed, the actions move up.
    return Offset(isRtl ? size.width - childSize.width : 0, math.max(0, math.min(top, size.height - childSize.height)));
  }

  @override
  bool shouldRelayout(ActionsPlace oldDelegate) =>
      oldDelegate.pictureHeight != pictureHeight || oldDelegate.offset != offset || oldDelegate.isRtl != isRtl;
}

/// The parts on the picture.
enum FeedPart {
  /// The name of the feed and the sound.
  top,

  /// The circle of the play icon.
  circle,

  /// The play icon or the spinner.
  center,

  /// The length below the play icon.
  length,

  /// The author, the text, and the links.
  information,
}

/// The places of the parts. The information uses the space below the top. The length does not show where the information is.
class FeedPartsLayout extends MultiChildLayoutDelegate {
  /// [lengthTop] is the distance from the center of the picture to the length, and [fade] is the soft edge of the information.
  /// [least] is the smallest height of the information without it.
  FeedPartsLayout({required this.lengthTop, required this.fade, required this.least});

  /// The distance from the center to the length.
  final double lengthTop;

  /// The soft edge above the information.
  final double fade;

  /// The smallest height of the information.
  final double least;

  @override
  void performLayout(Size size) {
    final wide = BoxConstraints(minWidth: size.width, maxWidth: size.width, maxHeight: size.height);
    final top = layoutChild(FeedPart.top, wide);
    positionChild(FeedPart.top, Offset.zero);
    var informationTop = double.infinity;
    if (hasChild(FeedPart.information)) {
      final space = math.max(0.0, size.height - top.height);
      final own = layoutChild(FeedPart.information, wide.copyWith(maxHeight: space));
      positionChild(FeedPart.information, Offset(0, size.height - own.height));
      informationTop = size.height - own.height + softEdge(space, fade: fade, least: least);
    }
    for (final part in [FeedPart.circle, FeedPart.center]) {
      if (!hasChild(part)) continue;
      final own = layoutChild(part, BoxConstraints.loose(size));
      positionChild(part, size.center(Offset.zero) - own.center(Offset.zero));
    }
    if (hasChild(FeedPart.length)) {
      final own = layoutChild(FeedPart.length, BoxConstraints.loose(size));
      final place = Offset((size.width - own.width) / 2, size.height / 2 + lengthTop);
      final isCovered = place.dy + own.height > math.min(informationTop, size.height);
      // Out of the picture, and the picture cuts it.
      positionChild(FeedPart.length, isCovered ? Offset(0, -size.height - own.height) : place);
    }
  }

  @override
  bool shouldRelayout(FeedPartsLayout oldDelegate) =>
      oldDelegate.lengthTop != lengthTop || oldDelegate.fade != fade || oldDelegate.least != least;
}

/// The information of a post on its shade. A long text scrolls below the top row, also with the arrow keys.
class FeedInformation extends StatefulWidget {
  /// Shows [children] with the space [padding]. A press on the text calls [onPress].
  const FeedInformation({
    super.key,
    required this.hasShade,
    required this.padding,
    required this.onPress,
    required this.children,
  });

  /// False when a shade is behind the complete picture.
  final bool hasShade;

  /// The space around the content.
  final EdgeInsets padding;

  /// A press on the text is a press on the picture.
  final VoidCallback? onPress;

  /// The content.
  final List<Widget> children;

  @override
  State<FeedInformation> createState() => _FeedInformationState();
}

class _FeedInformationState extends State<FeedInformation> with FocusRingState {
  final ScrollController _scroll = ScrollController();
  final FocusNode _node = FocusNode(debugLabel: 'post information');

  /// The content is higher than its space. Only then it takes the focus, because the user must scroll it.
  bool _isLong = false;

  @override
  void initState() {
    super.initState();
    _node.addListener(() => focusChanged(_node.hasPrimaryFocus));
  }

  @override
  void dispose() {
    _scroll.dispose();
    _node.dispose();
    super.dispose();
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.depth > 0) return false;
    final isLong = notification.metrics.maxScrollExtent > 1;
    if (isLong != _isLong) setState(() => _isLong = isLong);
    return false;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!node.hasPrimaryFocus || event is KeyUpEvent) return KeyEventResult.ignored;
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.arrowDown => 1,
      _ => 0,
    };
    if (step == 0) return KeyEventResult.ignored;
    final position = _scroll.position;
    final to = position.pixels + step * context.mono.size.targetMin;
    position.jumpTo(to.clamp(position.minScrollExtent, position.maxScrollExtent));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = FeedVideoGeometry(mono);
    final content = NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetrics,
      child: SingleChildScrollView(
        controller: _scroll,
        primary: false,
        physics: const ClampingScrollPhysics(),
        padding: widget.padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: geometry.informationGap,
          children: widget.children,
        ),
      ),
    );
    final least = lineOf(context, MonoTextSize.small) + widget.padding.bottom;
    return GestureDetector(
      onTap: widget.onPress,
      excludeFromSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fade = widget.hasShade
              ? softEdge(constraints.maxHeight, fade: geometry.informationFade, least: least)
              : 0.0;
          return CustomPaint(
            painter: widget.hasShade ? EdgeShade(color: mono.color.mediaShade, fade: fade, fadesUp: true) : null,
            child: Padding(
              padding: EdgeInsets.only(top: fade),
              child: Semantics(
                container: _isLong,
                explicitChildNodes: _isLong,
                label: _isLong ? MonoLocalizations.of(context).feedVideoInformation : null,
                focusable: _isLong,
                focused: _isLong ? isFocused : null,
                onFocus: _isLong && defaultTargetPlatform != TargetPlatform.iOS ? _node.requestFocus : null,
                child: Focus(
                  focusNode: _node,
                  // The node with the name tells the focus.
                  includeSemantics: false,
                  canRequestFocus: _isLong,
                  skipTraversal: !_isLong,
                  descendantsAreFocusable: true,
                  onKeyEvent: _onKey,
                  child: FocusRing(
                    show: _isLong && showsRing,
                    radius: 0,
                    form: FocusRingForm.inside,
                    child: DefaultTextStyle.merge(
                      style: textStyleOf(context, MonoTextSize.small, color: mono.color.mediaFg),
                      child: content,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

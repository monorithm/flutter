import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/widgets.dart';

import '../feedback/feedback.g.dart';
import '../l10n/localizations.dart';
import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'bottom_edge.dart';
import 'pressable.dart';
import 'text_style.dart';

/// A bar with Next or Done above the on-screen keyboard. The number keyboard of an iPhone has no such key.
///
/// It shows only on iOS, while [focusNode] has the focus and the keyboard is open. It is above the bars of the app that stay
/// above the keyboard, and the scroll to a field in [child] counts it as a part of the bottom edge. No press goes through it to
/// the page, also not the second press of a quick double press on its key.
class KeyboardBar extends StatefulWidget {
  /// Shows the bar for the field in [child].
  const KeyboardBar({super.key, required this.focusNode, this.onNext, required this.onDone, required this.child});

  /// The focus of the field.
  final FocusNode focusNode;

  /// Goes to the next field. Null: the bar shows Done.
  final VoidCallback? onNext;

  /// Closes the keyboard.
  final VoidCallback onDone;

  /// The field.
  final Widget child;

  @override
  State<KeyboardBar> createState() => _KeyboardBarState();
}

class _KeyboardBarState extends State<KeyboardBar> {
  final OverlayPortalController _portal = OverlayPortalController();

  /// The place of the bar above the bottom edge at the last press on its key, for the time of a double press. The bar goes away
  /// at the first press, and a control of the page is then at its place.
  double? _pressedAt;
  Timer? _pressTimer;

  bool get _isActive => defaultTargetPlatform == TargetPlatform.iOS && widget.focusNode.hasFocus;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_follow);
    if (widget.focusNode.hasFocus) _follow();
  }

  @override
  void didUpdateWidget(KeyboardBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode == widget.focusNode) return;
    oldWidget.focusNode.removeListener(_follow);
    widget.focusNode.addListener(_follow);
    // The overlay cannot change during the build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _follow();
    });
  }

  @override
  void dispose() {
    _pressTimer?.cancel();
    widget.focusNode.removeListener(_follow);
    super.dispose();
  }

  void _follow() {
    final shows = _isActive || _pressedAt != null;
    setState(() {
      if (shows != _portal.isShowing) shows ? _portal.show() : _portal.hide();
    });
  }

  void _press(double place, VoidCallback action) {
    _pressedAt = place;
    _pressTimer?.cancel();
    _pressTimer = Timer(kDoubleTapTimeout, () {
      _pressedAt = null;
      _follow();
    });
    action();
  }

  static double _heightOf(BuildContext context) {
    final mono = context.mono;
    final style = textStyleOf(context, MonoTextSize.body);
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return math.max(mono.size.targetMin, line + 2 * mono.space.x2);
  }

  @override
  Widget build(BuildContext context) {
    final shows = _isActive && MediaQuery.viewInsetsOf(context).bottom > 0;
    return BottomEdge(barsAboveKeyboard: shows ? _heightOf(context) : 0, child: _bar(BottomEdge.of(context)));
  }

  Widget _bar(double covered) => OverlayPortal(
    controller: _portal,
    overlayLocation: OverlayChildLocation.rootOverlay,
    overlayChildBuilder: (context) {
      if (!_isActive || MediaQuery.viewInsetsOf(context).bottom == 0) {
        final place = _pressedAt;
        if (place == null) return const SizedBox.shrink();
        return Positioned.fill(
          top: null,
          bottom: place,
          child: TextFieldTapRegion(
            child: AbsorbPointer(child: SizedBox(height: _heightOf(context))),
          ),
        );
      }
      final mono = context.mono;
      final words = MonoLocalizations.of(context);
      final onNext = widget.onNext;
      return Positioned(
        left: 0,
        right: 0,
        bottom: covered,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: mono.color.raised,
            border: Border(top: BorderSide(color: mono.color.line)),
          ),
          child: TextFieldTapRegion(
            child: SafeArea(
              top: false,
              bottom: false,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                heightFactor: 1,
                child: Pressable(
                  source: 'button',
                  moment: MonoMoment.press,
                  focusOnPress: false,
                  skipTraversal: true,
                  onPressed: () => _press(covered, onNext ?? widget.onDone),
                  builder: (context, state) => ConstrainedBox(
                    constraints: BoxConstraints(minHeight: _heightOf(context)),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: mono.space.x4),
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(
                          onNext != null ? words.commonNext : words.commonDone,
                          style: textStyleOf(
                            context,
                            MonoTextSize.body,
                            color: mono.color.accentText,
                            weight: mono.fontWeight.strong,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    child: widget.child,
  );
}

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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
/// above the keyboard, and the scroll to a field in [child] counts it as a part of the bottom edge.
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

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
    if (widget.focusNode.hasFocus) _onFocus();
  }

  @override
  void didUpdateWidget(KeyboardBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode == widget.focusNode) return;
    oldWidget.focusNode.removeListener(_onFocus);
    widget.focusNode.addListener(_onFocus);
    // The overlay cannot change during the build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onFocus();
    });
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    final shows = defaultTargetPlatform == TargetPlatform.iOS && widget.focusNode.hasFocus;
    if (shows != _portal.isShowing) setState(shows ? _portal.show : _portal.hide);
  }

  static double _heightOf(BuildContext context) {
    final mono = context.mono;
    final style = textStyleOf(context, MonoTextSize.body);
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return math.max(mono.size.targetMin, line + 2 * mono.space.x2);
  }

  @override
  Widget build(BuildContext context) {
    final edge = context.dependOnInheritedWidgetOfExactType<BottomEdge>();
    final shows = _portal.isShowing && MediaQuery.viewInsetsOf(context).bottom > 0;
    return BottomEdge(
      bars: edge?.bars ?? 0,
      barsAboveKeyboard: (edge?.barsAboveKeyboard ?? 0) + (shows ? _heightOf(context) : 0),
      child: _bar(context, edge?.barsAboveKeyboard ?? 0),
    );
  }

  Widget _bar(BuildContext context, double barsBelow) => OverlayPortal(
    controller: _portal,
    overlayLocation: OverlayChildLocation.rootOverlay,
    overlayChildBuilder: (context) {
      final bottom = MediaQuery.viewInsetsOf(context).bottom;
      if (bottom == 0) return const SizedBox.shrink();
      final mono = context.mono;
      final words = MonoLocalizations.of(context);
      final onNext = widget.onNext;
      return Positioned(
        left: 0,
        right: 0,
        bottom: bottom + barsBelow,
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
                  source: 'text-field',
                  moment: MonoMoment.press,
                  focusOnPress: false,
                  skipTraversal: true,
                  onPressed: onNext ?? widget.onDone,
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

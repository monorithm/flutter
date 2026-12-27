import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../feedback/feedback.g.dart';
import '../l10n/localizations.dart';
import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'pressable.dart';
import 'text_style.dart';

/// A bar with Next or Done above the on-screen keyboard. The number keyboard of an iPhone has no such key.
///
/// It shows only on iOS, while [focusNode] has the focus and the keyboard is open.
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
  }

  @override
  void didUpdateWidget(KeyboardBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode == widget.focusNode) return;
    oldWidget.focusNode.removeListener(_onFocus);
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    widget.focusNode.hasFocus ? _portal.show() : _portal.hide();
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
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
        bottom: bottom,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: mono.color.raised,
            border: Border(top: BorderSide(color: mono.color.line)),
          ),
          child: TextFieldTapRegion(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              heightFactor: 1,
              child: Pressable(
                source: 'text-field',
                moment: MonoMoment.press,
                focusOnPress: false,
                skipTraversal: true,
                onPressed: onNext ?? widget.onDone,
                builder: (context, state) => Padding(
                  padding: EdgeInsets.symmetric(horizontal: mono.space.x4),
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
      );
    },
    child: widget.child,
  );
}

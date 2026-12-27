import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import 'prose_blocks.dart';
import 'prose_look.dart';
import 'prose_paragraph.dart';

/// A code block. When it is wider than the text, it scrolls, and it takes the focus for the arrow keys.
class ProseCode extends StatefulWidget {
  /// Shows [runs] with the name [label].
  const ProseCode(this.runs, {super.key, required this.look, required this.label});

  /// The text.
  final List<MonoProseRun> runs;

  /// The styles and the sizes.
  final ProseLook look;

  /// The name of the block for a screen reader.
  final String label;

  @override
  State<ProseCode> createState() => _ProseCodeState();
}

class _ProseCodeState extends State<ProseCode> with FocusRingState {
  final ScrollController _scroll = ScrollController();
  final FocusNode _node = FocusNode(debugLabel: 'code');
  bool _scrolls = false;

  @override
  void dispose() {
    _scroll.dispose();
    _node.dispose();
    super.dispose();
  }

  bool _onSize(ScrollMetricsNotification notification) {
    final scrolls = notification.metrics.maxScrollExtent > 0;
    if (scrolls != _scrolls) setState(() => _scrolls = scrolls);
    return false;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    // With one of these keys, the key is for the app, for example Alt and the left arrow to go back.
    final isForApp = keys.isAltPressed || keys.isControlPressed || keys.isMetaPressed;
    if (event is KeyUpEvent || isForApp) return KeyEventResult.ignored;
    final position = _scroll.position;
    final line = 4 * widget.look.scaler.scale(widget.look.codeStyle.fontSize!);
    final to = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => position.pixels - line,
      LogicalKeyboardKey.arrowRight => position.pixels + line,
      LogicalKeyboardKey.home => 0.0,
      LogicalKeyboardKey.end => position.maxScrollExtent,
      _ => null,
    };
    if (to == null) return KeyEventResult.ignored;
    _scroll.jumpTo(to.clamp(0, position.maxScrollExtent));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    return Focus(
      focusNode: _node,
      canRequestFocus: _scrolls,
      skipTraversal: !_scrolls,
      includeSemantics: false,
      onFocusChange: focusChanged,
      onKeyEvent: _onKey,
      child: FocusRing(
        show: showsRing,
        radius: look.codeRadius,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(look.codeRadius),
          child: ColoredBox(
            color: look.fill,
            // Code goes from left to right in each layout.
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: _onSize,
                child: SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  padding: look.codePadding,
                  // The name is on the node of the text: a scroll view makes its own node around it.
                  child: Semantics(
                    container: true,
                    label: widget.label,
                    focusable: _scrolls,
                    focused: _scrolls && isFocused,
                    onFocus: _scrolls ? _node.requestFocus : null,
                    child: ProseParagraph(widget.runs, look: look, isBlock: true),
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

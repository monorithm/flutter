import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/file_name.dart';
import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/tokens.g.dart';

/// The file name in the header.
///
/// With a text size of more than 130 %, it wraps, and no part is cut. A long name can then have many lines: it scrolls in the
/// height that it gets, and it takes the focus for the arrow keys.
class DocumentName extends StatefulWidget {
  /// Shows [name].
  const DocumentName(this.name, {super.key, required this.maxHeight});

  /// The name with its extension.
  final String name;

  /// The largest height of a name that wraps.
  final double maxHeight;

  @override
  State<DocumentName> createState() => _DocumentNameState();
}

class _DocumentNameState extends State<DocumentName> with FocusRingState {
  final ScrollController _scroll = ScrollController();
  final FocusNode _node = FocusNode(debugLabel: 'name of the document');
  bool _scrolls = false;

  @override
  void dispose() {
    _scroll.dispose();
    _node.dispose();
    super.dispose();
  }

  bool _onSize(ScrollMetricsNotification message) {
    final scrolls = message.metrics.maxScrollExtent > 0;
    if (scrolls != _scrolls) setState(() => _scrolls = scrolls);
    return false;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final position = _scroll.position;
    final line = MediaQuery.textScalerOf(context).scale(context.mono.metrics(MonoTextSize.body).lineHeight);
    final to = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => position.pixels - line,
      LogicalKeyboardKey.arrowDown => position.pixels + line,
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
    final mono = context.mono;
    final name = Align(
      alignment: AlignmentDirectional.centerStart,
      child: FileName(
        widget.name,
        style: textStyleOf(context, MonoTextSize.body, color: mono.color.fgStrong, weight: mono.fontWeight.strong),
      ),
    );
    if (!wrapsFileTexts(context)) return name;
    return Focus(
      focusNode: _node,
      canRequestFocus: _scrolls,
      skipTraversal: !_scrolls,
      includeSemantics: false,
      onFocusChange: focusChanged,
      onKeyEvent: _onKey,
      child: FocusRing(
        show: showsRing,
        form: FocusRingForm.inside,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: widget.maxHeight),
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: _onSize,
            child: SingleChildScrollView(
              controller: _scroll,
              child: Semantics(
                container: true,
                focusable: _scrolls,
                focused: _scrolls && isFocused,
                onFocus: _scrolls ? _node.requestFocus : null,
                child: name,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

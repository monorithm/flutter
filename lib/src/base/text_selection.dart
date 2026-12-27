import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'text_style.dart';

// The parts of a text selection that the widgets layer does not draw: the handles, the menu, and the magnifier.

/// The look of the handles. The widgets layer gives the overlay, the drag, and the target of 48 px of each handle.
class EntrySelectionControls extends TextSelectionControls with TextSelectionHandleControls {
  /// Makes the controls. Use [instance], because a new object removes the handles.
  EntrySelectionControls();

  /// The one instance.
  static final EntrySelectionControls instance = EntrySelectionControls();

  static const double _side = 20;

  /// A computer has no handles. A size of zero also removes their target.
  static bool get _isPhone => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => true,
    _ => false,
  };

  @override
  Size getHandleSize(double textLineHeight) => _isPhone ? const Size.square(_side) : Size.zero;

  @override
  Offset getHandleAnchor(TextSelectionHandleType type, double textLineHeight) => switch (type) {
    TextSelectionHandleType.left => const Offset(_side, 0),
    TextSelectionHandleType.right => Offset.zero,
    TextSelectionHandleType.collapsed => const Offset(_side / 2, -4),
  };

  @override
  Widget buildHandle(BuildContext context, TextSelectionHandleType type, double textLineHeight, [VoidCallback? onTap]) {
    if (!_isPhone) return const SizedBox.shrink();
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: onTap,
      child: CustomPaint(size: const Size.square(_side), painter: _HandlePainter(context.mono.color.accent, type)),
    );
  }
}

class _HandlePainter extends CustomPainter {
  const _HandlePainter(this.color, this.type);

  final Color color;
  final TextSelectionHandleType type;

  @override
  void paint(Canvas canvas, Size size) {
    final round = Radius.circular(size.width / 2);
    final box = Offset.zero & size;
    canvas.drawRRect(switch (type) {
      TextSelectionHandleType.left => RRect.fromRectAndCorners(
        box,
        topLeft: round,
        bottomLeft: round,
        bottomRight: round,
      ),
      TextSelectionHandleType.right => RRect.fromRectAndCorners(
        box,
        topRight: round,
        bottomLeft: round,
        bottomRight: round,
      ),
      TextSelectionHandleType.collapsed => RRect.fromRectAndRadius(box, round),
    }, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HandlePainter oldDelegate) => oldDelegate.color != color || oldDelegate.type != type;
}

/// The menu of a text selection. On iOS 16 or newer the system draws it. Else the package draws it.
Widget entryContextMenu(BuildContext context, EditableTextState state) {
  if (SystemContextMenu.isSupportedByField(state)) return SystemContextMenu.editableText(editableTextState: state);
  return TextMenu(anchors: state.contextMenuAnchors, items: state.contextMenuButtonItems);
}

/// The menu of a text selection in the look of the design.
class TextMenu extends StatelessWidget {
  /// Shows [items] near [anchors].
  const TextMenu({super.key, required this.anchors, required this.items});

  /// The places above and below the selection.
  final TextSelectionToolbarAnchors anchors;

  /// The actions of the text.
  final List<ContextMenuButtonItem> items;

  static String? _label(WidgetsLocalizations words, ContextMenuButtonItem item) => switch (item.kind) {
    ContextMenuButtonKind.cut => words.cutButtonLabel,
    ContextMenuButtonKind.copy => words.copyButtonLabel,
    ContextMenuButtonKind.paste => words.pasteButtonLabel,
    ContextMenuButtonKind.selectAll => words.selectAllButtonLabel,
    _ => item.label,
  };

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final words = WidgetsLocalizations.of(context);
    final safe = MediaQuery.paddingOf(context) + EdgeInsets.all(mono.space.x2);
    final below = anchors.secondaryAnchor ?? anchors.primaryAnchor;
    return Padding(
      padding: safe,
      child: CustomSingleChildLayout(
        delegate: TextSelectionToolbarLayoutDelegate(
          anchorAbove: anchors.primaryAnchor - Offset(safe.left, safe.top + mono.space.x2),
          anchorBelow: below - Offset(safe.left, safe.top - mono.space.x6),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: mono.color.raised,
            borderRadius: BorderRadius.circular(mono.radius.md),
            border: Border.all(color: mono.color.line),
            boxShadow: mono.shadow.overlay,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in items)
                  if (_label(words, item) case final label?)
                    Semantics(
                      button: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: item.onPressed,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: mono.size.targetMin, minWidth: mono.size.targetMin),
                          child: Center(
                            widthFactor: 1,
                            heightFactor: 1,
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: mono.space.x3),
                              child: Text(label, style: textStyleOf(context, MonoTextSize.small)),
                            ),
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The magnifier of a text that a finger selects.
class EntryMagnifier extends StatelessWidget {
  /// Shows the text at the place of [info].
  const EntryMagnifier({super.key, required this.info});

  /// The configuration for an EditableText.
  static final TextMagnifierConfiguration configuration = TextMagnifierConfiguration(
    magnifierBuilder: (context, controller, info) => switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS => EntryMagnifier(info: info),
      _ => null,
    },
  );

  static const Size _size = Size(96, 40);
  static const double _gap = 24;
  static const double _scale = 1.25;

  /// The place of the finger and of the caret.
  final ValueNotifier<MagnifierInfo> info;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: info,
    builder: (context, info, _) {
      final line = info.currentLineBoundaries;
      final x = info.globalGesturePosition.dx.clamp(line.left, line.right);
      final wanted = Rect.fromCenter(
        center: Offset(x, info.caretRect.center.dy - _size.height / 2 - _gap),
        width: _size.width,
        height: _size.height,
      );
      final box = MagnifierController.shiftWithinBounds(bounds: Offset.zero & MediaQuery.sizeOf(context), rect: wanted);
      return Positioned(
        left: box.left,
        top: box.top,
        child: RawMagnifier(
          size: _size,
          magnificationScale: _scale,
          // The lens shows the line of the caret.
          focalPointOffset: Offset(x - box.center.dx, info.caretRect.center.dy - box.center.dy),
          decoration: MagnifierDecoration(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_size.height / 2),
              side: BorderSide(color: context.mono.color.line),
            ),
          ),
        ),
      );
    },
  );
}

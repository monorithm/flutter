import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'text_style.dart';

// The parts of a text selection that the widgets layer does not draw: the handles, the menu, and the magnifier.

/// The look of the handles. The widgets layer gives the overlay, the drag, and the target of 48 px of each handle.
///
/// - Android: a drop below the text.
/// - iOS: a line along the text line, with a dot at the upper end of the start handle and at the lower end of the end handle. A
///   selection with no text has no handle.
class EntrySelectionControls extends TextSelectionControls with TextSelectionHandleControls {
  /// Makes the controls. Use [instance], or keep the object: a new one removes the handles.
  EntrySelectionControls({this.directionOf, this.showsHandles, this.onSpokenCopy});

  /// The one instance for a text from left to right.
  static final EntrySelectionControls instance = EntrySelectionControls();

  /// The direction of the text. Null: from left to right.
  ///
  /// The widgets layer tells only the left and the right handle. In a text from right to left, the right one is at the start.
  final ValueGetter<TextDirection?>? directionOf;

  /// False: the handles do not show now, and they take no press. Null: they always take it.
  final ValueListenable<bool>? showsHandles;

  /// Called before a screen reader copies the selection, or cuts it.
  final VoidCallback? onSpokenCopy;

  // EditableText calls these two only for the action of a screen reader.
  @override
  void handleCopy(TextSelectionDelegate delegate, [ClipboardStatusNotifier? clipboardStatus]) => onSpokenCopy?.call();

  @override
  void handleCut(TextSelectionDelegate delegate, [ClipboardStatusNotifier? clipboardStatus]) => onSpokenCopy?.call();

  /// The width of a handle. A drag that starts here is always a drag of the handle. In the rest of the target, the text also gets
  /// it.
  static const double _side = 20;

  /// The dot of a handle on iOS, and the width of its line.
  static const double _dot = 10, _line = 2;

  /// A computer has no handles. A size of zero also removes their target.
  static bool get _isPhone => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => true,
    _ => false,
  };

  static bool get _hasLines => defaultTargetPlatform == TargetPlatform.iOS;

  bool _isStart(TextSelectionHandleType type) => directionOf?.call() == TextDirection.rtl
      ? type == TextSelectionHandleType.right
      : type == TextSelectionHandleType.left;

  @override
  Size getHandleSize(double textLineHeight) => !_isPhone
      ? Size.zero
      : _hasLines
      ? Size(_side, textLineHeight + _dot)
      : const Size.square(_side);

  // The point of the handle that is at the lower end of the text line.
  @override
  Offset getHandleAnchor(TextSelectionHandleType type, double textLineHeight) => _hasLines
      ? Offset(_side / 2, _isStart(type) ? textLineHeight + _dot : textLineHeight)
      : switch (type) {
          TextSelectionHandleType.left => const Offset(_side, 0),
          TextSelectionHandleType.right => Offset.zero,
          TextSelectionHandleType.collapsed => const Offset(_side / 2, -4),
        };

  @override
  Widget buildHandle(BuildContext context, TextSelectionHandleType type, double textLineHeight, [VoidCallback? onTap]) {
    if (!_isPhone || _hasLines && type == TextSelectionHandleType.collapsed) return const SizedBox.shrink();
    final handle = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: onTap,
      child: CustomPaint(
        size: getHandleSize(textLineHeight),
        painter: _HandlePainter(context.mono.color.accent, type, isStart: _hasLines ? _isStart(type) : null),
      ),
    );
    final shows = showsHandles;
    if (shows == null) return handle;
    // EditableText makes a handle that does not show only transparent, and it is above the control below the field.
    return ValueListenableBuilder(
      valueListenable: shows,
      builder: (context, shows, handle) => IgnorePointer(ignoring: !shows, child: handle),
      child: handle,
    );
  }
}

class _HandlePainter extends CustomPainter {
  const _HandlePainter(this.color, this.type, {this.isStart});

  final Color color;
  final TextSelectionHandleType type;

  /// The handle at the start or at the end, for the line with a dot. Null: a drop.
  final bool? isStart;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    if (isStart case final isStart?) return _paintLine(canvas, size, paint, isStart);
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
    }, paint);
  }

  void _paintLine(Canvas canvas, Size size, Paint paint, bool isStart) {
    const radius = EntrySelectionControls._dot / 2, half = EntrySelectionControls._line / 2;
    final middle = size.width / 2;
    // The line goes to the center of the dot, thus the two have no space between them.
    canvas
      ..drawRect(
        Rect.fromLTRB(middle - half, isStart ? radius : 0, middle + half, isStart ? size.height : size.height - radius),
        paint,
      )
      ..drawCircle(Offset(middle, isStart ? radius : size.height - radius), radius, paint);
  }

  @override
  bool shouldRepaint(_HandlePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.type != type || oldDelegate.isStart != isStart;
}

/// The menu of a text selection. On iOS 16 or newer the system draws it. Else the package draws it.
Widget entryContextMenu(BuildContext context, EditableTextState state) {
  if (SystemContextMenu.isSupportedByField(state)) {
    return SystemContextMenu.editableText(editableTextState: state);
  }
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
    ContextMenuButtonKind.lookUp => words.lookUpButtonLabel,
    ContextMenuButtonKind.searchWeb => words.searchWebButtonLabel,
    ContextMenuButtonKind.share => words.shareButtonLabel,
    // Null for the scan of a text with the camera: the widgets layer has no name for it.
    _ => item.label,
  };

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final words = WidgetsLocalizations.of(context);
    final safe = MediaQuery.paddingOf(context) + EdgeInsets.all(mono.space.x2);
    final below = anchors.secondaryAnchor ?? anchors.primaryAnchor;
    final corner = Offset(safe.left, safe.top);
    final isPhone = EntrySelectionControls._isPhone;
    final buttons = [
      for (final item in items)
        if (_label(words, item) case final label?) _TextMenuButton(label: label, onPressed: item.onPressed),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: safe,
      child: CustomSingleChildLayout(
        // A phone has one row above the selection. A computer has a list at the pointer.
        delegate: isPhone
            ? TextSelectionToolbarLayoutDelegate(
                // The dot of a start handle of iOS is above the text.
                anchorAbove:
                    anchors.primaryAnchor -
                    corner -
                    Offset(0, EntrySelectionControls._hasLines ? mono.space.x4 : mono.space.x2),
                anchorBelow: below - corner + Offset(0, mono.space.x6),
              )
            : DesktopTextSelectionToolbarLayoutDelegate(anchor: anchors.primaryAnchor - corner),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: mono.color.raised,
            borderRadius: BorderRadius.circular(mono.radius.md),
            boxShadow: mono.shadow.overlay,
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(mono.radius.md),
              border: Border.all(color: mono.color.line),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(mono.radius.md),
              child: SingleChildScrollView(
                scrollDirection: isPhone ? Axis.horizontal : Axis.vertical,
                child: isPhone
                    ? Row(mainAxisSize: MainAxisSize.min, children: buttons)
                    : IntrinsicWidth(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: buttons,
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

class _TextMenuButton extends StatefulWidget {
  const _TextMenuButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  State<_TextMenuButton> createState() => _TextMenuButtonState();
}

class _TextMenuButtonState extends State<_TextMenuButton> {
  bool _isActive = false;

  void _set(bool isActive) => setState(() => _isActive = isActive);

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Semantics(
      container: true,
      button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _set(true),
        onExit: (_) => _set(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          onTap: widget.onPressed,
          child: ColoredBox(
            color: _isActive ? mono.color.selected : mono.color.raised,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: mono.size.targetMin, minWidth: mono.size.targetMin),
              child: Align(
                alignment: EntrySelectionControls._isPhone ? Alignment.center : AlignmentDirectional.centerStart,
                widthFactor: 1,
                heightFactor: 1,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: mono.space.x3),
                  child: Text(widget.label, style: textStyleOf(context, MonoTextSize.small)),
                ),
              ),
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
      // ignore-rule: The place of a finger on the screen.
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

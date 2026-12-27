import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/motion.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'document.dart';
import 'editor_model.dart';
import 'editor_text.dart';
import 'texts.dart';
import 'toolbar.dart';

/// The menu with the four text formats at a selection by a mouse, a trackpad, or a keyboard. For a selection by touch, the edit
/// menu of the system shows.
class SelectionMenu extends StatefulWidget {
  /// Shows the menu for the text of [text].
  const SelectionMenu({super.key, required this.text, required this.model, required this.texts, required this.child});

  /// The state of the text.
  final GlobalKey<EditorTextState> text;

  /// The text.
  final EditorModel model;

  /// The names.
  final EditorTexts texts;

  /// The text on the screen.
  final Widget child;

  @override
  State<SelectionMenu> createState() => SelectionMenuState();
}

/// The state of [SelectionMenu].
class SelectionMenuState extends State<SelectionMenu> with SingleTickerProviderStateMixin {
  final OverlayPortalController _portal = OverlayPortalController();
  late final AnimationController _show;
  Timer? _timer;
  bool _isOpen = false;
  bool _isPressed = false;
  bool _byTouch = false;
  bool _hasMouse = false;
  Rect? _area;
  TextSelection? _last;
  ProseDocument? _lastText;

  @override
  void initState() {
    super.initState();
    _show = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve)
      ..addStatusListener((status) {
        if (status == AnimationStatus.dismissed) _portal.hide();
      });
    _hasMouse = RendererBinding.instance.mouseTracker.mouseIsConnected;
    RendererBinding.instance.mouseTracker.addListener(_onMouse);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
  }

  @override
  void dispose() {
    RendererBinding.instance.mouseTracker.removeListener(_onMouse);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _timer?.cancel();
    _show.dispose();
    super.dispose();
  }

  void _onMouse() => _hasMouse = RendererBinding.instance.mouseTracker.mouseIsConnected;

  /// The kind of the pointer that started the selection.
  void pressedBy(PointerDeviceKind kind) {
    _isPressed = true;
    _byTouch = kind != PointerDeviceKind.mouse && kind != PointerDeviceKind.trackpad;
  }

  void _onPointer(PointerEvent event) {
    if (!_isPressed || event is! PointerUpEvent && event is! PointerCancelEvent) return;
    _isPressed = false;
    if (_selection != null && !_isOpen) _wait();
  }

  TextSelection? get _selection {
    final value = widget.model.value;
    final hasFocus = widget.text.currentState?.widget.focusNode.hasFocus ?? false;
    return hasFocus && value.isActive && !value.selection.isCollapsed ? value.selection : null;
  }

  /// Runs after each frame in which the selection, the text, or its place changed.
  void update() {
    final selection = _selection, document = widget.model.value.document;
    final isSame = selection == _last;
    final isSameText = identical(document, _lastText);
    _last = selection;
    _lastText = document;
    if (selection == null) {
      hide();
      return;
    }
    if (isSame && isSameText) {
      // The text scrolled. While the menu waits, the scroll comes from the selection itself.
      if (_isOpen && _place() != _area) hide();
      return;
    }
    // A format changes the nodes of the selected text: the menu stays at the same text.
    if (_isOpen && isSame) return _open();
    hide();
    _wait();
  }

  void _wait() {
    _timer?.cancel();
    if (_byTouch || !_hasMouse) return;
    // The menu shows after the same time as its fade in.
    _timer = Timer(context.mono.duration.fast, _open);
  }

  Rect? _place() => widget.text.currentState?.touch.selectedArea;

  void _open() {
    _timer = null;
    if (!mounted) return;
    final area = _isPressed || _byTouch || _selection == null || (widget.text.currentState?.touch.hasMenu ?? true)
        ? null
        : _place();
    if (area == null) {
      hide();
      return;
    }
    setState(() => _area = area);
    _isOpen = true;
    _portal.show();
    _show
      ..duration = context.mono.duration.fast
      ..forward();
  }

  /// Closes the menu. The result is false when it is not open.
  bool hide() {
    _timer?.cancel();
    _timer = null;
    if (!_isOpen) return false;
    _isOpen = false;
    _show
      ..reverseDuration = context.mono.duration.press
      ..reverse();
    return true;
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _portal,
    overlayLocation: OverlayChildLocation.rootOverlay,
    overlayChildBuilder: _menu,
    child: widget.child,
  );

  Widget _menu(BuildContext context) {
    final mono = context.mono;
    final geometry = RichTextEditorGeometry(mono);
    final isReduced = reducedMotionOf(context);
    final area = _area ?? Rect.zero;
    final row = ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.selectionMenuGap,
        children: [
          for (final format in EditorFormat.letters)
            FormatButton(
              format: format,
              texts: widget.texts,
              formats: widget.model.formats,
              canRequestFocus: false,
              onPressed: () => pressFormat(this.context, widget.model, format),
            ),
        ],
      ),
    );
    return Positioned.fill(
      child: CustomSingleChildLayout(
        delegate: _MenuPlace(
          area: area,
          gap: geometry.selectionMenuOffset,
          margin: mono.space.x2,
          safe: MediaQuery.paddingOf(context),
        ),
        child: _MenuMotion(
          show: _show,
          easing: mono.easing,
          // It starts nearer to the selection.
          travel: isReduced ? 0 : geometry.selectionMenuTravel,
          scale: isReduced ? 1 : mono.scale.menuIn,
          isAbove: _MenuPlace.isAbove(area, MediaQuery.paddingOf(context).top, _height(mono.size.controlMd, geometry)),
          child: TextFieldTapRegion(
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              label: widget.texts.selectionMenu,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: mono.color.raised,
                  borderRadius: BorderRadius.circular(geometry.selectionMenuRadius),
                  boxShadow: mono.shadow.overlay,
                ),
                child: Padding(padding: EdgeInsets.all(geometry.selectionMenuPadding), child: row),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static double _height(double button, RichTextEditorGeometry geometry) =>
      button + 2 * geometry.selectionMenuPadding + geometry.selectionMenuOffset;
}

class _MenuMotion extends StatelessWidget {
  const _MenuMotion({
    required this.show,
    required this.easing,
    required this.travel,
    required this.scale,
    required this.isAbove,
    required this.child,
  });

  final AnimationController show;
  final MonoEasing easing;
  final double travel, scale;
  final bool isAbove;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: show,
    builder: (context, child) {
      final isLeaving = show.status == AnimationStatus.reverse;
      final amount = isLeaving ? easing.easeIn.transform(show.value) : easing.easeOut.transform(show.value);
      // The menu only fades out.
      final rest = isLeaving ? 0.0 : 1 - amount;
      return IgnorePointer(
        ignoring: isLeaving,
        child: Opacity(
          opacity: amount,
          child: Transform.translate(
            offset: Offset(0, rest * travel * (isAbove ? 1 : -1)),
            child: Transform.scale(
              scale: 1 - rest * (1 - scale),
              alignment: isAbove ? Alignment.bottomCenter : Alignment.topCenter,
              child: child,
            ),
          ),
        ),
      );
    },
    child: child,
  );
}

/// In the center above the selection, or below it when there is no space above.
class _MenuPlace extends SingleChildLayoutDelegate {
  const _MenuPlace({required this.area, required this.gap, required this.margin, required this.safe});

  final Rect area;
  final double gap, margin;
  final EdgeInsets safe;

  static bool isAbove(Rect area, double safeTop, double height) => area.top - height >= safeTop;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: constraints.maxWidth - 2 * margin - safe.horizontal, maxHeight: constraints.maxHeight);

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final first = safe.left + margin, last = size.width - safe.right - margin - childSize.width;
    final x = math.max(first, math.min(area.center.dx - childSize.width / 2, last));
    final y = isAbove(area, safe.top, childSize.height + gap) ? area.top - gap - childSize.height : area.bottom + gap;
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_MenuPlace oldDelegate) => oldDelegate.area != area || oldDelegate.safe != safe;
}

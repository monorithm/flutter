import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../app/mono_window.dart';
import '../components/bottom_sheet/sheet_route.dart';
import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'anchored_surface.dart';
import 'field_value.dart';
import 'full_screen.dart';

/// The surface of a field, for example the list of a select: next to the field, or a bottom sheet on a phone.
///
/// - The container comes from the window at the opening. An open surface keeps its container.
/// - The field and its surface are one field: [onFocusChange] gives one message when the focus comes in, and one message when
///   it goes out. A move between the field and its surface gives no message.
/// - It emits the moments open and close.
/// - Escape that the user holds closes only the surface, and not the dialog around the field.
class FieldSurface extends StatefulWidget {
  /// Opens [surface] or [sheet] for the field that [builder] makes.
  const FieldSurface({
    super.key,
    required this.controller,
    required this.source,
    required this.label,
    required this.surface,
    this.sheet,
    this.screen,
    this.keepsFocus = false,
    this.fieldNode,
    this.initialFocusNode,
    this.modalFocusNode,
    this.matchesWidth = false,
    this.maxWidth = double.infinity,
    this.maxHeight = double.infinity,
    this.gap = 4,
    this.onOpenChanged,
    this.onFocusChange,
    required this.builder,
  });

  /// Opens and closes the surface.
  final MonoOverlayController controller;

  /// The id of the contract, for the moments.
  final String source;

  /// The name of the sheet for a screen reader.
  final String label;

  /// Builds the content next to the field. A [RaisedBox] goes around it.
  final WidgetBuilder surface;

  /// Builds the parts of the sheet for a phone. Give this one or [screen].
  final SheetParts Function(BuildContext context)? sheet;

  /// Builds the content over the full screen of a phone, for a list with a search.
  final WidgetBuilder? screen;

  /// True: the focus stays in the text of the field while the surface next to it is open.
  final bool keepsFocus;

  /// The control that gets the focus back.
  final FocusNode? fieldNode;

  /// The control that gets the focus at the open.
  final FocusNode? initialFocusNode;

  /// The control that gets the focus in the sheet or in the full screen, if it is a different one.
  final FocusNode? modalFocusNode;

  /// True: the surface is as wide as the field, or wider.
  final bool matchesWidth;

  /// The maximum width next to the field.
  final double maxWidth;

  /// The maximum height next to the field.
  final double maxHeight;

  /// The gap to the field.
  final double gap;

  /// Called at the open and at the start of the close.
  final ValueChanged<bool>? onOpenChanged;

  /// Called when the focus comes into the field or its surface, and when it goes out of the two.
  final ValueChanged<bool>? onFocusChange;

  /// Builds the field. `focused` is true while the focus is in the field or in its surface.
  final Widget Function(BuildContext context, bool focused) builder;

  @override
  State<FieldSurface> createState() => _FieldSurfaceState();
}

class _FieldSurfaceState extends State<FieldSurface> {
  final MonoOverlayController _next = MonoOverlayController();

  /// The sheet or the full screen.
  final MonoOverlayController _modal = MonoOverlayController();
  bool _isIn = false;
  bool _isInModal = false;
  bool _wasModalOpen = false;
  bool _focused = false;

  /// True after Escape closed the surface, until the next press of the key.
  bool _isEscapeOver = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onController);
    _next.addListener(_onSurface);
    _modal.addListener(_onSurface);
  }

  @override
  void didUpdateWidget(FieldSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    oldWidget.controller.removeListener(_onController);
    widget.controller.addListener(_onController);
  }

  @override
  void dispose() {
    FieldFocus.forget(_followFocus);
    widget.controller.removeListener(_onController);
    _next.dispose();
    _modal.dispose();
    super.dispose();
  }

  void _onController() {
    if (!widget.controller.isOpen) {
      _isEscapeOver = HardwareKeyboard.instance.isLogicalKeyPressed(LogicalKeyboardKey.escape);
      _next.close();
      _modal.close();
    } else if (!_next.isOpen && !_modal.isOpen) {
      (MonoWindow.of(context).opensSheets ? _modal : _next).open();
    }
  }

  // Escape, Back, or a press outside closed the surface.
  void _onSurface() {
    if (!_next.isOpen && !_modal.isOpen) widget.controller.close();
    if (widget.screen == null || _modal.isOpen == _wasModalOpen) return;
    _wasModalOpen = _modal.isOpen;
    _onModal(_wasModalOpen);
  }

  void _followFocus() {
    final focused = _isIn || _isInModal || _modal.isOpen;
    if (!mounted || focused == _focused) return;
    if (focused) FieldFocus.comes(_followFocus);
    setState(() => _focused = focused);
    widget.onFocusChange?.call(focused);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
    if (event is KeyDownEvent) _isEscapeOver = false;
    return _isEscapeOver && event is KeyRepeatEvent ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  void _onModal(bool open) {
    widget.onOpenChanged?.call(open);
    // The modal surface is not below the field in the tree.
    afterFocusMoves(() {
      _isInModal = _modal.isOpen;
      _followFocus();
    });
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onKeyEvent: _onKey,
    onFocusChange: (focused) {
      _isIn = focused;
      _followFocus();
    },
    child: _modalFor(context),
  );

  Widget _modalFor(BuildContext context) {
    final next = AnchoredSurface(
      controller: _next,
      source: widget.source,
      surface: (context) => RaisedBox(child: Builder(builder: widget.surface)),
      gap: widget.gap,
      matchesWidth: widget.matchesWidth,
      maxWidth: widget.maxWidth,
      maxHeight: widget.maxHeight,
      movesFocus: !widget.keepsFocus,
      initialFocusNode: widget.initialFocusNode,
      returnFocusNode: widget.fieldNode,
      onOpenChanged: widget.onOpenChanged,
      child: widget.builder(context, _focused),
    );
    if (widget.screen case final screen?) {
      return ControlledScreen(
        controller: _modal,
        source: widget.source,
        label: widget.label,
        // The screen is for a phone, also in a narrow window of a computer.
        builder: (context) => MonoTheme(
          density: MonoDensity.touch,
          child: Builder(builder: screen),
        ),
        initialFocusNode: widget.modalFocusNode ?? widget.initialFocusNode,
        child: next,
      );
    }
    return ControlledSheet(
      controller: _modal,
      source: widget.source,
      label: widget.label,
      builder: widget.sheet!,
      initialFocusNode: widget.modalFocusNode ?? widget.initialFocusNode,
      onOpenChanged: _onModal,
      child: next,
    );
  }
}

/// Closes the surface of [node] for the key Tab, and moves the focus to the next control or to the one before.
void leaveByTab(MonoOverlayController controller, FocusNode node, {required bool forward}) {
  controller.close();
  node.requestFocus();
  // The surface is in the focus order until the next build.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (node.context == null || !node.hasPrimaryFocus) return;
    forward ? node.nextFocus() : node.previousFocus();
  });
}

/// Runs [work] after a sheet took the focus or gave it back. The sheet does it at the end of the next frame, and Flutter moves
/// the focus after that.
void afterFocusMoves(VoidCallback work) => WidgetsBinding.instance
  ..addPostFrameCallback((_) => scheduleMicrotask(() => scheduleMicrotask(work)))
  ..ensureVisualUpdate();

/// The look of a surface next to a control: the raised fill, the overlay shadow, and the large radius.
class RaisedBox extends StatelessWidget {
  /// Puts [child] on a raised surface.
  const RaisedBox({super.key, required this.child});

  /// The content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final corners = BorderRadius.circular(mono.radius.lg);
    return DecoratedBox(
      decoration: BoxDecoration(color: mono.color.raised, borderRadius: corners, boxShadow: mono.shadow.overlay),
      child: ClipRRect(borderRadius: corners, child: child),
    );
  }
}

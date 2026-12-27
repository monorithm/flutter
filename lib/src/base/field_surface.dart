import 'dart:async';

import 'package:flutter/widgets.dart';

import '../app/mono_window.dart';
import '../components/bottom_sheet/sheet_route.dart';
import '../theme/mono_theme.dart';
import 'anchored_surface.dart';
import 'field_value.dart';

/// The surface of a field, for example the list of a select: next to the field, or a bottom sheet on a phone.
///
/// - The container comes from the window at the opening. An open surface keeps its container.
/// - The field and its surface are one field: [onFocusChange] gives one message when the focus comes in, and one message when
///   it goes out. A move between the field and its surface gives no message.
/// - It emits the moments open and close.
class FieldSurface extends StatefulWidget {
  /// Opens [surface] or [sheet] for the field that [builder] makes.
  const FieldSurface({
    super.key,
    required this.controller,
    required this.source,
    required this.label,
    required this.surface,
    required this.sheet,
    this.fieldNode,
    this.initialFocusNode,
    this.matchesWidth = false,
    this.maxWidth = double.infinity,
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

  /// Builds the parts of the sheet.
  final SheetParts Function(BuildContext context) sheet;

  /// The control that gets the focus back.
  final FocusNode? fieldNode;

  /// The control that gets the focus at the open.
  final FocusNode? initialFocusNode;

  /// True: the surface is as wide as the field, or wider.
  final bool matchesWidth;

  /// The maximum width next to the field.
  final double maxWidth;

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
  final MonoOverlayController _sheet = MonoOverlayController();
  bool _isIn = false;
  bool _isSheetOpen = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onController);
    _next.addListener(_onSurface);
    _sheet.addListener(_onSurface);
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
    _sheet.dispose();
    super.dispose();
  }

  void _onController() {
    if (!widget.controller.isOpen) {
      _next.close();
      _sheet.close();
    } else if (!_next.isOpen && !_sheet.isOpen) {
      (MonoWindow.of(context).opensSheets ? _sheet : _next).open();
    }
  }

  // Escape, Back, or a press outside closed the surface.
  void _onSurface() {
    if (!_next.isOpen && !_sheet.isOpen) widget.controller.close();
  }

  void _followFocus() {
    final focused = _isIn || _isSheetOpen;
    if (!mounted || focused == _focused) return;
    if (focused) FieldFocus.comes(_followFocus);
    setState(() => _focused = focused);
    widget.onFocusChange?.call(focused);
  }

  void _onSheet(bool open) {
    widget.onOpenChanged?.call(open);
    // The sheet is not below the field in the tree.
    afterFocusMoves(() {
      _isSheetOpen = _sheet.isOpen;
      _followFocus();
    });
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: (focused) {
      _isIn = focused;
      _followFocus();
    },
    child: ControlledSheet(
      controller: _sheet,
      source: widget.source,
      label: widget.label,
      builder: widget.sheet,
      initialFocusNode: widget.initialFocusNode,
      onOpenChanged: _onSheet,
      child: AnchoredSurface(
        controller: _next,
        source: widget.source,
        surface: (context) => _FocusableAgain(
          child: RaisedBox(child: Builder(builder: widget.surface)),
        ),
        gap: widget.gap,
        matchesWidth: widget.matchesWidth,
        maxWidth: widget.maxWidth,
        initialFocusNode: widget.initialFocusNode,
        returnFocusNode: widget.fieldNode,
        onOpenChanged: widget.onOpenChanged,
        child: widget.builder(context, _focused),
      ),
    ),
  );
}

/// A scope that was closed keeps `descendantsAreFocusable` at false, also for its next open.
class _FocusableAgain extends StatefulWidget {
  const _FocusableAgain({required this.child});

  final Widget child;

  @override
  State<_FocusableAgain> createState() => _FocusableAgainState();
}

class _FocusableAgainState extends State<_FocusableAgain> {
  bool _isDone = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isDone) return;
    _isDone = true;
    FocusScope.of(context).descendantsAreFocusable = true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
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

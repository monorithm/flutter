import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/anchored_surface.dart';
import '../../base/directed_text.dart';
import '../../base/popup_host.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../bottom_sheet/sheet_header.dart';
import '../bottom_sheet/sheet_route.dart';

export '../../base/popup_host.dart' show MonoOverlayContainer;

/// The width of a [MonoPopover]. A bottom sheet has the full width.
enum MonoPopoverSize {
  /// 300 px, for a small task.
  md,

  /// 400 px, for a list.
  lg,
}

/// The edge of the trigger that a [MonoPopover] aligns with.
enum MonoPopoverAlign {
  /// The start edge.
  start,

  /// The center.
  center,

  /// The end edge.
  end,
}

/// A small task with one to three controls, next to the control that opens it.
///
/// To name a control, use a tooltip. For a list of actions, use a menu. For a decision that stops the task, use a dialog.
///
/// The page behind the popover stays active. On a phone, and in a window of less than 768 px, the same task opens in a bottom
/// sheet.
///
/// [builder] makes the trigger. It opens the popover with `onPressed: controller.toggle`, and it keeps its hover look while the
/// popover is open.
///
/// When the page hides the trigger, for example after a turn of the phone, an open popover stays in the window with its text. For
/// this, a page that hides the full part with the popover keeps the part in the tree, as `Visibility` does with `maintainState`.
///
/// ```dart
/// MonoPopover(
///   title: 'Share the list',
///   description: 'Each person with the link can see it.',
///   contentBuilder: (context, close) => MonoButton(
///     variant: MonoButtonVariant.primary,
///     onPressed: () {
///       _copyLink();
///       close();
///     },
///     child: const Text('Copy the link'),
///   ),
///   builder: (context, controller) => MonoButton(onPressed: controller.toggle, child: const Text('Share')),
/// )
/// ```
class MonoPopover extends StatefulWidget {
  /// Makes the popover of the control that [builder] makes.
  const MonoPopover({
    super.key,
    required this.title,
    this.titleHidden = false,
    this.description,
    required this.contentBuilder,
    this.size = MonoPopoverSize.md,
    this.flush = false,
    this.align = MonoPopoverAlign.start,
    this.container,
    this.controller,
    this.onOpenChanged,
    this.initialFocusNode,
    this.closeLabel,
    required this.builder,
  });

  /// The name of the task, for example "Share the list".
  final String title;

  /// True: the content draws its own title. [title] stays the name for a screen reader.
  final bool titleHidden;

  /// One line of help below the title. With [titleHidden], only a screen reader gets it.
  final String? description;

  /// Builds the controls of the task. Call `close` when the task is complete. An action that also opens a dialog calls `close`
  /// first: the focus then goes to the trigger after the dialog.
  final Widget Function(BuildContext context, VoidCallback close) contentBuilder;

  /// The width.
  final MonoPopoverSize size;

  /// True: the content has no padding, and it draws its rows to the edges of the popover or of the sheet. The title and the
  /// description keep their padding.
  final bool flush;

  /// The edge of the trigger that the popover aligns with. The popover always stays in the window.
  final MonoPopoverAlign align;

  /// The place of the task. Null: a bottom sheet on a phone and in a window of less than 768 px, else a popover. An open task
  /// keeps its place.
  final MonoOverlayContainer? container;

  /// Opens and closes the popover from a different place.
  final MonoOverlayController? controller;

  /// Tells that the popover opened or closed. The moments open and close come first.
  ///
  /// It also tells the close when the app removes an open popover, for example together with its row or its page.
  final ValueChanged<bool>? onOpenChanged;

  /// The control that gets the focus at the open. The default is the first control. In a bottom sheet, it is the title, because
  /// a focus in a text field opens the keyboard of the phone.
  final FocusNode? initialFocusNode;

  /// The name of the close button of the bottom sheet. The default is "Close" in the language of the app.
  final String? closeLabel;

  /// Builds the trigger.
  final Widget Function(BuildContext context, MonoOverlayController controller) builder;

  @override
  State<MonoPopover> createState() => _MonoPopoverState();
}

class _MonoPopoverState extends State<MonoPopover> {
  final GlobalKey<PopupHostState> _host = GlobalKey();
  final FocusNode _surface = FocusNode(debugLabel: 'popover', skipTraversal: true);
  final FocusNode _title = FocusNode(debugLabel: 'popover title', skipTraversal: true);

  @override
  void dispose() {
    disposeAfterFrame(_surface);
    disposeAfterFrame(_title);
    super.dispose();
  }

  void _close() => _host.currentState?.close();

  Widget _content(BuildContext context) => DefaultTextStyle(
    style: textStyleOf(context, MonoTextSize.body, color: context.mono.color.fg),
    child: Builder(builder: (context) => widget.contentBuilder(context, _close)),
  );

  Widget? _description(BuildContext context) => switch (widget.description) {
    final text? => DirectedText(
      text,
      style: textStyleOf(context, MonoTextSize.caption, color: context.mono.color.fgMuted),
    ),
    null => null,
  };

  Widget _buildSurface(BuildContext context) {
    final mono = context.mono;
    final geometry = PopoverGeometry(mono);
    final space = EdgeInsets.all(geometry.surfacePadding);
    final description = _description(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      scopesRoute: true,
      namesRoute: true,
      role: SemanticsRole.dialog,
      label: widget.title,
      hint: widget.description,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: mono.color.raised,
          borderRadius: BorderRadius.circular(mono.radius.lg),
          boxShadow: mono.shadow.overlay,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(mono.radius.lg),
          child: _TabWay(
            node: _surface,
            onLeave: _host.currentState!.leaveByTab,
            child: SingleChildScrollView(
              primary: false,
              padding: widget.flush ? EdgeInsets.zero : space,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: geometry.surfaceGap,
                children: [
                  if (!widget.titleHidden)
                    Padding(
                      padding: widget.flush ? space.copyWith(bottom: 0) : EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: geometry.headerGap,
                        children: [
                          Semantics(
                            header: true,
                            headingLevel: 2,
                            child: DirectedText(
                              widget.title,
                              style: textStyleOf(
                                context,
                                MonoTextSize.body,
                                weight: mono.fontWeight.strong,
                                color: mono.color.fgStrong,
                              ),
                            ),
                          ),
                          ?description,
                        ],
                      ),
                    ),
                  _content(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  SheetParts _buildSheet(BuildContext context) {
    final description = widget.titleHidden ? null : _description(context);
    final side = context.mono.space.x4;
    return SheetParts(
      description: widget.description,
      header: SheetHeader(
        title: widget.titleHidden ? '' : widget.title,
        titleNode: _title,
        closeLabel: widget.closeLabel,
        onClose: _close,
      ),
      // The last control does not touch the bottom edge of a screen that has no safe area.
      padding: widget.flush ? EdgeInsets.zero : EdgeInsets.fromLTRB(side, 0, side, side),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PopoverGeometry(context.mono).surfaceGap,
        children: [
          if (description != null)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.flush ? side : 0),
              child: description,
            ),
          _content(context),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final geometry = PopoverGeometry(context.mono);
    final width = switch (widget.size) {
      MonoPopoverSize.md => geometry.surfaceWidth,
      MonoPopoverSize.lg => geometry.surfaceWidthLarge,
    };
    return PopupHost(
      key: _host,
      controller: widget.controller,
      source: 'popover',
      label: widget.title,
      container: widget.container,
      align: switch (widget.align) {
        MonoPopoverAlign.start => SurfaceAlign.start,
        MonoPopoverAlign.center => SurfaceAlign.center,
        MonoPopoverAlign.end => SurfaceAlign.end,
      },
      gap: geometry.surfaceOffset,
      minWidth: width,
      maxWidth: width,
      staysWhenHidden: true,
      initialFocusNode: widget.initialFocusNode ?? _surface,
      sheetFocusNode: widget.initialFocusNode ?? _title,
      onOpenChanged: widget.onOpenChanged,
      surface: _buildSurface,
      sheet: _buildSheet,
      builder: widget.builder,
    );
  }
}

/// The way of Tab in a popover: through its controls, and then out of it. The surface gets the focus when it has no control.
class _TabWay extends StatefulWidget {
  const _TabWay({required this.node, required this.onLeave, required this.child});

  final FocusNode node;
  final void Function({required bool back}) onLeave;
  final Widget child;

  @override
  State<_TabWay> createState() => _TabWayState();
}

class _TabWayState extends State<_TabWay> {
  @override
  void initState() {
    super.initState();
    widget.node.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.node.removeListener(_onFocus);
    super.dispose();
  }

  /// The first or the last control, or the surface when it has no control.
  FocusNode? _end({required bool last}) {
    final policy = FocusTraversalGroup.of(context);
    return last
        ? policy.findLastFocus(widget.node, ignoreCurrentFocus: true)
        : policy.findFirstFocus(widget.node, ignoreCurrentFocus: true);
  }

  /// The surface gives the focus to the first control.
  void _onFocus() {
    if (!widget.node.hasPrimaryFocus) return;
    final first = _end(last: false);
    if (first != widget.node) first?.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.tab || event is KeyUpEvent) return KeyEventResult.ignored;
    final focused = FocusManager.instance.primaryFocus;
    // A surface that opened from the popover has its own way.
    if (focused?.nearestScope != node.nearestScope) return KeyEventResult.ignored;
    final back = HardwareKeyboard.instance.isShiftPressed;
    if (focused != node && focused != _end(last: !back)) return KeyEventResult.ignored;
    widget.onLeave(back: back);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: widget.node, includeSemantics: false, onKeyEvent: _onKey, child: widget.child);
}

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/field_value.dart';
import '../../base/focus_ring.dart';
import '../../base/group_name.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/reveal.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../icons/mono_icon.dart';
import '../../icons/icons.g.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The look and the semantics of one section: the header, and the content below it.
class AccordionSectionView extends StatefulWidget {
  /// Makes the section.
  const AccordionSectionView({
    super.key,
    required this.title,
    required this.summary,
    required this.content,
    required this.open,
    required this.isFirst,
    required this.isLast,
    required this.headingLevel,
    required this.header,
    required this.area,
    required this.onPressed,
    required this.onOpen,
    required this.onTouched,
    required this.onMove,
  });

  /// The title of the header.
  final String title;

  /// The line below the title.
  final String? summary;

  /// The content.
  final Widget content;

  /// The state.
  final bool open;

  /// True for the first section: its header has the upper corners of the container.
  final bool isFirst;

  /// True for the last section: its closed header has the lower corners of the container.
  final bool isLast;

  /// The level of the heading.
  final int headingLevel;

  /// The focus node of the header.
  final FocusNode header;

  /// The focus node of the full section. It only tells if the focus is in it.
  final FocusNode area;

  /// The action of the header.
  final VoidCallback onPressed;

  /// Opens the section with no press, when a form goes to a field in its content.
  final VoidCallback onOpen;

  /// Called for each pointer that goes down in the content.
  final VoidCallback onTouched;

  /// The change of the height of the content, before each layout of the motion.
  final ValueChanged<double> onMove;

  @override
  State<AccordionSectionView> createState() => _AccordionSectionViewState();
}

class _AccordionSectionViewState extends State<AccordionSectionView> {
  /// The content comes into the tree at the first open, or at the start in a form. Then it stays there, with its state.
  late bool _isBuilt = widget.open;

  @override
  void didUpdateWidget(AccordionSectionView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _isBuilt = _isBuilt || widget.open;
  }

  @override
  Widget build(BuildContext context) {
    _isBuilt = _isBuilt || FormScope.isAround(context);
    final mono = context.mono;
    final geometry = AccordionGeometry(mono);
    final time = reducedMotionOf(context) ? Duration.zero : mono.duration.base;
    final name = joinSpoken(context, [widget.title, widget.summary]) ?? '';
    return Focus(
      focusNode: widget.area,
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!widget.isFirst)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: geometry.containerRing),
              child: ColoredBox(
                color: mono.color.lineSubtle,
                child: SizedBox(height: geometry.sectionLine),
              ),
            ),
          _header(context, geometry, name, time),
          Reveal(
            open: widget.open,
            keepsContent: true,
            duration: time,
            onMove: widget.onMove,
            onOpen: widget.onOpen,
            child: _isBuilt ? _content(context, geometry, name) : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, AccordionGeometry geometry, String name, Duration time) {
    final mono = context.mono;
    final ring = geometry.containerRing;
    final isLower = widget.isLast && !widget.open;
    BorderRadius corners(double radius) => BorderRadius.vertical(
      top: widget.isFirst ? Radius.circular(radius) : Radius.zero,
      bottom: isLower ? Radius.circular(radius) : Radius.zero,
    );
    // One node for a screen reader: a button that is also a heading.
    return MergeSemantics(
      child: Semantics(
        header: true,
        headingLevel: widget.headingLevel,
        child: Pressable(
          source: 'accordion',
          moment: widget.open ? MonoMoment.close : MonoMoment.open,
          focusNode: widget.header,
          target: false,
          label: name,
          value: spokenOpen(context, open: widget.open),
          expanded: widget.open,
          onPressed: widget.onPressed,
          builder: (context, state) => FocusRing(
            show: state.ring,
            form: FocusRingForm.inside,
            corners: corners(mono.radius.lg),
            child: Stack(
              children: [
                // The ring of the container shows around the fill.
                PositionedDirectional(
                  start: ring,
                  end: ring,
                  top: widget.isFirst ? ring : 0,
                  bottom: isLower ? ring : 0,
                  child: SmoothBox(
                    decoration: BoxDecoration(
                      color: state.pressed
                          ? mono.color.pressed
                          : state.hovered
                          ? mono.color.hover
                          : mono.color.hover.withValues(alpha: 0),
                      borderRadius: corners(mono.radius.lg - ring),
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: mono.size.accordionHeader),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: geometry.headerPaddingInline,
                      vertical: geometry.headerPaddingBlock,
                    ),
                    child: Row(
                      children: [
                        Expanded(child: _texts(context, geometry, isPressed: state.pressed)),
                        SizedBox(width: geometry.headerGap),
                        _Chevron(open: widget.open, size: geometry.chevronSize, time: time),
                      ],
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

  Widget _texts(BuildContext context, AccordionGeometry geometry, {required bool isPressed}) {
    final mono = context.mono;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DirectedText(
          widget.title,
          style: textStyleOf(
            context,
            MonoTextSize.accordionTitle,
            color: mono.color.fgStrong,
            weight: mono.fontWeight.strong,
          ),
        ),
        if (widget.summary case final summary? when summary.isNotEmpty) ...[
          SizedBox(height: geometry.textGap),
          DirectedText(
            summary,
            // The muted color has too little contrast on the pressed fill of the light theme.
            style: textStyleOf(context, MonoTextSize.small, color: isPressed ? mono.color.fg2 : mono.color.fgMuted),
          ),
        ],
      ],
    );
  }

  Widget _content(BuildContext context, AccordionGeometry geometry, String name) => Semantics(
    // A region must have a name. On a phone, the header directly before the content has it.
    role: name.isEmpty || stopsAtGroups ? null : SemanticsRole.region,
    container: true,
    explicitChildNodes: true,
    label: name.isEmpty ? null : shownBefore(name),
    child: Listener(
      onPointerDown: (_) => widget.onTouched(),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: geometry.contentPaddingInline,
          end: geometry.contentPaddingInline,
          bottom: geometry.contentPaddingBlockEnd,
        ),
        child: SizedBox(
          width: double.infinity,
          child: DefaultTextStyle(
            style: textStyleOf(context, MonoTextSize.prose, color: context.mono.color.fg2),
            child: widget.content,
          ),
        ),
      ),
    ),
  );
}

/// It points down for a closed section and up for an open one. It turns in the time of the height.
class _Chevron extends StatefulWidget {
  const _Chevron({required this.open, required this.size, required this.time});

  final bool open;
  final double size;
  final Duration time;

  @override
  State<_Chevron> createState() => _ChevronState();
}

class _ChevronState extends State<_Chevron> with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    value: widget.open ? 1 : 0,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void didUpdateWidget(_Chevron oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open == widget.open) return;
    _turn
      ..duration = widget.time
      ..reverseDuration = widget.time;
    widget.open ? _turn.forward() : _turn.reverse();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _turn,
    builder: (context, child) =>
        Transform.rotate(angle: math.pi * context.mono.easing.easeInOut.transform(_turn.value), child: child),
    child: MonoIcon(MonoIcons.chevron, size: widget.size, color: context.mono.color.fg2),
  );
}

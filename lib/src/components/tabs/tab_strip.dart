import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/held_size.dart';
import '../../base/in_view.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/roving.dart';
import '../../base/text_style.dart';
import '../../l10n/localizations.dart';
import '../../l10n/formats.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// What the strip shows of one view.
typedef StripTab = ({Object? id, String label, String? count, bool enabled, String? disabledReason});

/// The list of the tabs on one line, with the line of the selected tab. It scrolls when the width is too small.
class TabStrip extends StatefulWidget {
  /// Makes the list.
  const TabStrip({
    super.key,
    required this.label,
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  /// The name of the list.
  final String label;

  /// The tabs.
  final List<StripTab> tabs;

  /// The index of the selected tab, or null.
  final int? selected;

  /// Called for a press on a tab, and when a key moves the focus to a tab.
  final ValueChanged<int> onSelected;

  @override
  State<TabStrip> createState() => TabStripState();
}

/// The state of a [TabStrip].
class TabStripState extends State<TabStrip> with TickerProviderStateMixin {
  final ScrollController _scroll = ScrollController();

  /// Changes when the tabs or the list get a different width, also with no new widget, for example for a larger text.
  final ValueNotifier<ScrollMetrics?> _metrics = ValueNotifier(null);
  final GlobalKey _row = GlobalKey();
  final Map<Object?, FocusNode> _nodes = {};

  // The distance of the line to its place, thus a new layout moves the line at once.
  late final AnimationController _left = AnimationController.unbounded(vsync: this, value: 0);
  late final AnimationController _width = AnimationController.unbounded(vsync: this, value: 0);

  RenderTabRow? get _box => _row.currentContext?.findRenderObject() as RenderTabRow?;

  Object? _idOf(TabStrip strip) => strip.selected == null ? null : strip.tabs[strip.selected!].id;

  @override
  void initState() {
    super.initState();
    _show(widget.selected, animates: false);
  }

  /// True for a selected tab that did not come into view, because the list had no layout.
  bool _waits = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The page shows now.
    if (!TickerMode.valuesOf(context).enabled || !_waits) return;
    _waits = false;
    _show(widget.selected, animates: false);
  }

  @override
  void didUpdateWidget(TabStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    final gone = {for (final tab in oldWidget.tabs) tab.id}.difference({for (final tab in widget.tabs) tab.id});
    gone.forEach(_nodes.remove);
    if (_idOf(oldWidget) == _idOf(widget)) return;
    final box = _box;
    final from = oldWidget.selected;
    final to = oldWidget.tabs.indexWhere((tab) => tab.id == _idOf(widget));
    if (box == null || !box.hasSize || from == null || to < 0 || reducedMotionOf(context)) {
      _left.value = 0;
      _width.value = 0;
    } else {
      final old = box.tabRect(from), next = box.tabRect(to);
      final spring = LastInput.isKey ? context.mono.spring.quick : context.mono.spring.control;
      _move(_left, old.left - next.left, spring);
      _move(_width, old.width - next.width, spring);
    }
    _show(widget.selected);
  }

  void _move(AnimationController controller, double distance, SpringDescription spring) {
    final velocity = controller.velocity;
    controller.value += distance;
    springTo(controller, 0, spring, velocity: velocity, precision: 0.1);
  }

  /// Moves the focus to the selected tab, or to the first tab when none is selected.
  void focusSelected() {
    final tab =
        widget.tabs.elementAtOrNull(widget.selected ?? -1) ??
        widget.tabs.where((tab) => tab.enabled).firstOrNull ??
        widget.tabs.firstOrNull;
    _nodes[tab?.id]?.requestFocus();
  }

  /// Shows the tab that gets the focus. After a key, the page also scrolls up or down to it.
  void _showFocused(BuildContext tab, int index) {
    _show(index);
    if (!LastInput.isKey) return;
    final id = widget.tabs[index].id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (tab.mounted && (_nodes[id]?.hasFocus ?? false)) bringIntoView(tab, margin: tab.mono.space.x2);
    });
  }

  /// Scrolls until all of the tab shows, with its focus ring. At an end of the list, the ring is outside of the list.
  void _show(int? index, {bool animates = true}) {
    if (index == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _box;
      if (!mounted || box == null || !_scroll.hasClients || index >= box.childCount) return;
      final position = _scroll.position;
      // The page is below a different page from its first frame.
      if (!box.hasSize || !position.hasContentDimensions) {
        _waits = true;
        return;
      }
      final ring = _ringSpace(context.mono);
      final tab = box.tabRect(index);
      final isRtl = position.axisDirection == AxisDirection.left;
      final start = (isRtl ? box.size.width - tab.right : tab.left) - ring;
      final end = start + tab.width + 2 * ring;
      final view = position.viewportDimension;
      final double to;
      if (start < position.pixels || end - start > view) {
        to = start;
      } else if (end > position.pixels + view) {
        to = end - view;
      } else {
        return;
      }
      final target = to.clamp(position.minScrollExtent, position.maxScrollExtent);
      if (!animates || reducedMotionOf(context)) {
        position.jumpTo(target);
      } else {
        position.animateTo(
          target,
          duration: travelTime(context.mono, target - position.pixels),
          curve: context.mono.easing.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _left.dispose();
    _width.dispose();
    _scroll.dispose();
    _metrics.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = TabsGeometry(mono);
    final ring = _ringSpace(mono);
    final tabs = widget.tabs;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: mono.color.line, width: geometry.listLine),
        ),
      ),
      // The first tab starts at the edge of the list, thus its focus ring shows outside of the list.
      child: ClipRect(
        clipper: _StripClipper(_scroll, _metrics, ring, Directionality.of(context)),
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (notification) {
            _metrics.value = notification.metrics;
            return false;
          },
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: EdgeInsets.only(bottom: geometry.listLine),
            child: Semantics(
              role: tabs.isEmpty ? null : SemanticsRole.tabBar,
              container: true,
              explicitChildNodes: true,
              label: widget.label,
              child: RovingGroup(
                axis: Axis.horizontal,
                visitsDisabled: true,
                returnsToSelected: true,
                scrollsIntoView: false,
                child: TabRow(
                  key: _row,
                  selected: widget.selected,
                  left: _left,
                  width: _width,
                  gap: mono.space.x6,
                  color: mono.color.fgStrong,
                  height: geometry.indicatorHeight,
                  radius: geometry.indicatorRadius,
                  overlap: geometry.indicatorOverlap,
                  children: [for (var index = 0; index < tabs.length; index++) _tab(context, index)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int index) {
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final tab = widget.tabs[index];
    final selected = index == widget.selected;
    return RovingItem(
      key: ValueKey(tab.id),
      enabled: tab.enabled,
      selected: selected,
      onReached: () => widget.onSelected(index),
      builder: (context, node, tabStop) {
        _nodes[tab.id] = node;
        return Pressable(
          source: 'tabs',
          focusNode: node,
          skipTraversal: !tabStop,
          moment: null,
          onPressed: tab.enabled ? () => widget.onSelected(index) : null,
          onFocusChange: (focused) {
            if (focused) _showFocused(context, index);
          },
          target: false,
          role: PressRole.none,
          semanticsRole: SemanticsRole.tab,
          selected: selected,
          label: tab.count == null ? tab.label : words.tabsCount(tab.label, tab.count!),
          value: words.commonPosition(formats.number(index + 1), formats.number(widget.tabs.length)),
          hint: tab.enabled ? null : tab.disabledReason ?? words.commonDisabled,
          builder: (context, state) => _TabLook(
            tab: tab,
            selected: selected,
            state: state,
            isFirst: index == 0,
            isLast: index == widget.tabs.length - 1,
          ),
        );
      },
    );
  }
}

double _ringSpace(MonoTokens mono) => mono.focus.ringWidth + mono.focus.ringOffset;

class _TabLook extends StatelessWidget {
  const _TabLook({
    required this.tab,
    required this.selected,
    required this.state,
    required this.isFirst,
    required this.isLast,
  });

  final StripTab tab;
  final bool selected;
  final PressState state;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = TabsGeometry(mono);
    // Half of the gap on each side belongs to the target of the tab.
    final half = mono.space.x6 / 2;
    Widget label(FontWeight weight, Color? color) => DirectedText(
      tab.label,
      maxLines: 1,
      style: textStyleOf(context, MonoTextSize.body, weight: weight, color: color),
    );
    return Padding(
      padding: EdgeInsetsDirectional.only(start: isFirst ? 0 : half, end: isLast ? 0 : half),
      child: FocusRing(
        show: state.ring,
        child: SmoothOpacity(
          opacity: state.enabled ? 1 : mono.opacity.disabled,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: mono.size.controlLg,
              minWidth: mono.size.targetMin - (isFirst && isLast ? 0 : half),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: geometry.tabPaddingInline),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: geometry.countGap,
                children: [
                  Smooth<Color>(
                    value: selected
                        ? mono.color.fgStrong
                        : state.hovered
                        ? mono.color.fg
                        : mono.color.fgMuted,
                    lerp: mixColor,
                    // The space of the strong weight stays, thus the tabs do not move.
                    builder: (context, color, _) => HeldSize(
                      others: [label(mono.fontWeight.strong, null)],
                      child: label(selected ? mono.fontWeight.strong : mono.fontWeight.regular, color),
                    ),
                  ),
                  if (tab.count case final count?) _Count(count),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = TabsGeometry(mono);
    return DecoratedBox(
      decoration: BoxDecoration(color: mono.color.selected, borderRadius: BorderRadius.circular(mono.radius.full)),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: geometry.countHeight, minWidth: geometry.countMinWidth),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: geometry.countPaddingInline),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              textDirection: TextDirection.ltr,
              style: textStyleOf(
                context,
                MonoTextSize.caption,
                color: mono.color.fg2,
                weight: mono.fontWeight.strong,
                tabular: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cuts the list at its sides. At an end of the scroll, the focus ring of the first or of the last tab shows after the side.
class _StripClipper extends CustomClipper<Rect> {
  _StripClipper(this.scroll, Listenable metrics, this.ring, this.direction)
    : super(reclip: Listenable.merge([scroll, metrics]));

  final ScrollController scroll;
  final double ring;
  final TextDirection direction;

  @override
  Rect getClip(Size size) {
    var (start, end) = (ring, ring);
    if (scroll.hasClients && scroll.position.hasContentDimensions) {
      start = (ring - scroll.position.extentBefore).clamp(0, ring);
      end = (ring - scroll.position.extentAfter).clamp(0, ring);
    }
    return EdgeInsetsDirectional.fromSTEB(start, ring, end, ring).resolve(direction).inflateRect(Offset.zero & size);
  }

  // The widths of the tabs can be different with each new widget.
  @override
  bool shouldReclip(_StripClipper oldClipper) => true;
}

/// A [RenderTabRow] with its tabs.
class TabRow extends MultiChildRenderObjectWidget {
  /// Makes the row.
  const TabRow({
    super.key,
    required this.selected,
    required this.left,
    required this.width,
    required this.gap,
    required this.color,
    required this.height,
    required this.radius,
    required this.overlap,
    super.children,
  });

  /// The index of the selected tab, or null.
  final int? selected;

  /// The distance of the line to its place.
  final Animation<double> left;

  /// The difference of the line to its width.
  final Animation<double> width;

  /// The gap between two tabs. Half of it is in the target of each tab.
  final double gap;

  /// The color of the line.
  final Color color;

  /// The height of the line.
  final double height;

  /// The radius of the line.
  final double radius;

  /// The part of the line below the row.
  final double overlap;

  @override
  RenderTabRow createRenderObject(BuildContext context) =>
      RenderTabRow(this, textDirection: Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderTabRow renderObject) => renderObject
    ..textDirection = Directionality.of(context)
    ..look = this;
}

/// The row of the tabs. It paints the line of the selected tab, because it knows the place of each tab.
class RenderTabRow extends RenderFlex {
  /// Makes the row with the values of [_look].
  RenderTabRow(this._look, {super.textDirection}) : super(mainAxisSize: MainAxisSize.min);

  TabRow _look;

  /// The values of the widget.
  set look(TabRow look) {
    _look = look;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _look.left.addListener(markNeedsPaint);
    _look.width.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _look.left.removeListener(markNeedsPaint);
    _look.width.removeListener(markNeedsPaint);
    super.detach();
  }

  /// The place of the tab [index] in the row, without the gaps in its target.
  Rect tabRect(int index) {
    final tab = getChildrenAsList()[index];
    final half = _look.gap / 2;
    final start = index == 0 ? 0.0 : half;
    final end = index == childCount - 1 ? 0.0 : half;
    final rect = (tab.parentData! as FlexParentData).offset & tab.size;
    return EdgeInsetsDirectional.only(start: start, end: end).resolve(textDirection).deflateRect(rect);
  }

  /// The place of the line in this frame, or null when no tab is selected.
  Rect? get indicator {
    final selected = _look.selected;
    if (selected == null || selected >= childCount) return null;
    final tab = tabRect(selected);
    final bottom = size.height + _look.overlap;
    return Rect.fromLTWH(
      tab.left + _look.left.value,
      bottom - _look.height,
      math.max(0, tab.width + _look.width.value),
      _look.height,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (indicator case final line?) {
      context.canvas.drawRRect(
        RRect.fromRectAndRadius(line.shift(offset), Radius.circular(_look.radius)),
        Paint()..color = _look.color,
      );
    }
  }
}

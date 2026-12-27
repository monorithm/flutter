import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'page_flow.dart';

/// A part of a pagination that can have the focus.
@immutable
class PagePart {
  const PagePart._(this._id);

  /// The control of a page.
  const PagePart.page(int page) : this._(page);

  /// The arrow to the page before.
  static const PagePart previous = PagePart._('previous');

  /// The arrow to the page after.
  static const PagePart next = PagePart._('next');

  /// The button that loads more.
  static const PagePart more = PagePart._('more');

  /// The count.
  static const PagePart count = PagePart._('count');

  final Object _id;

  @override
  bool operator ==(Object other) => other is PagePart && other._id == _id;

  @override
  int get hashCode => _id.hashCode;

  @override
  String toString() => '$_id';
}

/// The pages of a list, with an arrow at each end.
class PaginationPages extends StatelessWidget {
  /// Makes the part.
  const PaginationPages({
    super.key,
    required this.label,
    required this.page,
    required this.slots,
    required this.shortSlots,
    required this.isShort,
    required this.onShort,
    required this.count,
    required this.onPageChanged,
    required this.nodeOf,
  });

  /// The name for a screen reader.
  final String label;

  /// The current page.
  final int page;

  /// The pages that show. Null is a gap.
  final List<int?> slots;

  /// The pages that show in a place that is too narrow for [slots]. Each of them is also in [slots].
  final List<int?> shortSlots;

  /// The last value of [onShort]. The controls that do not show then do not get the focus.
  final bool isShort;

  /// Tells after the layout if [shortSlots] show.
  final ValueChanged<bool> onShort;

  /// The number of the pages.
  final int count;

  /// Called with the new page.
  final ValueChanged<int> onPageChanged;

  /// The node of a part.
  final FocusNode Function(PagePart part) nodeOf;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = PaginationGeometry(mono);
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    const arrow = MonoIcon(MonoIcons.chevronRight);
    PageFlowItem item(PagePart part, Widget child, {bool inShort = true}) => PageFlowItem(
      key: ValueKey(part),
      inShort: inShort,
      child: ExcludeFocus(
        excluding: isShort && !inShort,
        child: Semantics(role: SemanticsRole.listItem, container: true, explicitChildNodes: true, child: child),
      ),
    );
    bool hasGapAfter(List<int?> slots, int slot) {
      final index = slots.indexOf(slot);
      return index >= 0 && index + 1 < slots.length && slots[index + 1] == null;
    }

    PageFlowItem gap(int slot) => PageFlowItem(
      key: ValueKey(('gap', slot)),
      inFull: hasGapAfter(slots, slot),
      inShort: hasGapAfter(shortSlots, slot),
      isSign: true,
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: geometry.gapPadding),
          child: Text('\u2026', style: textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted)),
        ),
      ),
    );
    return Semantics(
      role: SemanticsRole.navigation,
      container: true,
      explicitChildNodes: true,
      label: label,
      child: Semantics(
        role: SemanticsRole.list,
        container: true,
        explicitChildNodes: true,
        child: PageFlow(
          gap: geometry.pageGap,
          onShort: onShort,
          children: [
            item(
              PagePart.previous,
              _PageControl(
                focusNode: nodeOf(PagePart.previous),
                name: words.paginationPreviousPage,
                isArrow: true,
                onPressed: page <= 1 ? null : () => onPageChanged(page - 1),
                // The icon mirrors in a right-to-left layout, and the turn then stays correct.
                child: const RotatedBox(quarterTurns: 2, child: arrow),
              ),
            ),
            for (final slot in slots.nonNulls) ...[
              item(
                PagePart.page(slot),
                _PageControl(
                  focusNode: nodeOf(PagePart.page(slot)),
                  name: words.paginationPage(formats.number(slot)),
                  current: slot == page,
                  onPressed: () => slot == page ? null : onPageChanged(slot),
                  child: Text(formats.number(slot), maxLines: 1, softWrap: false),
                ),
                inShort: shortSlots.contains(slot),
              ),
              if (hasGapAfter(slots, slot) || hasGapAfter(shortSlots, slot)) gap(slot),
            ],
            item(
              PagePart.next,
              _PageControl(
                focusNode: nodeOf(PagePart.next),
                name: words.paginationNextPage,
                isArrow: true,
                onPressed: page >= count ? null : () => onPageChanged(page + 1),
                child: arrow,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageControl extends StatelessWidget {
  const _PageControl({
    required this.focusNode,
    required this.name,
    this.isArrow = false,
    this.current = false,
    required this.onPressed,
    required this.child,
  });

  final FocusNode focusNode;
  final String name;
  final bool isArrow;
  final bool current;
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = PaginationGeometry(mono);
    final corners = BorderRadius.circular(mono.radius.md);
    return Pressable(
      source: 'pagination',
      focusNode: focusNode,
      target: false,
      // A press on the current page changes nothing, thus it has no moment.
      moment: current ? null : MonoMoment.select,
      label: name,
      selected: isArrow ? null : current,
      // An arrow has only an icon, thus a tip shows its name.
      tip: isArrow ? name : null,
      onPressed: onPressed,
      builder: (context, state) {
        final fill = current
            ? mono.color.selected
            : state.pressed
            ? mono.color.pressed
            : state.hovered
            ? mono.color.hover
            : mono.color.hover.withValues(alpha: 0);
        final color = isArrow
            ? mono.color.fg
            : current
            ? mono.color.fgStrong
            : mono.color.fg2;
        return FocusRing(
          show: state.ring,
          radius: mono.radius.md,
          child: SmoothOpacity(
            opacity: state.enabled ? 1 : mono.opacity.disabled,
            child: SmoothBox(
              decoration: BoxDecoration(
                color: fill,
                borderRadius: corners,
                border: Border.all(
                  color: current ? mono.color.line : mono.color.line.withValues(alpha: 0),
                  width: geometry.currentBorder,
                ),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: mono.size.controlMd, minHeight: mono.size.controlMd),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: geometry.pagePadding),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Smooth<Color>(
                      value: color,
                      lerp: mixColor,
                      builder: (context, color, _) => DefaultTextStyle.merge(
                        style: textStyleOf(
                          context,
                          MonoTextSize.small,
                          color: color,
                          weight: current ? mono.fontWeight.strong : mono.fontWeight.regular,
                        ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

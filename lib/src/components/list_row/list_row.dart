import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/focus_after.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/plain_copy.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../base/tinted_area.dart';
import '../../base/whole_number.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/direction.dart';
import '../../l10n/true_minus.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../badge/badge.dart';
import 'list_item.dart';
import 'list_scope.dart';

export 'list.dart';

/// The look of a [MonoListRow].
enum MonoListRowVariant {
  /// A row of a list. It goes from edge to edge of the list.
  plain,

  /// One row that stands alone, with a border and a chevron.
  outline,
}

/// One item with its most important value, for example an order. The full row is one link or one button.
///
/// ```dart
/// MonoListRow.link(
///   start: const MonoAvatar(name: 'Sam Rivera', decorative: true),
///   title: 'Sam Rivera',
///   text: '#1048',
///   code: true,
///   value: 'EUR 48.00',
///   badge: const MonoBadge('Paid', tone: MonoTone.info),
///   onPressed: open,
/// )
/// ```
///
/// Use [MonoListRow.link] for a row that opens a page, and [MonoListRow.button] for a row that opens a surface of the same
/// screen or that starts an action. Two rows or more are in a [MonoList]. A name with its value and no action, for example a
/// phone number, is not a row: use a `MonoKeyValueList`.
///
/// The full row is one target, thus it has no place for a menu or for a second action. Put this control next to the row:
///
/// ```dart
/// Row(
///   children: [
///     Expanded(child: MonoListRow.link(title: 'Black shirt', value: 'EUR 48.00', onPressed: open)),
///     MonoMenu(
///       label: 'Actions of Black shirt',
///       items: [MonoMenuItem(label: 'Edit', onSelected: edit)],
///       builder: (context, controller) => MonoIconButton(
///         label: 'Actions of Black shirt',
///         icon: const MonoIcon(MonoIcons.more),
///         onPressed: controller.toggle,
///       ),
///     ),
///   ],
/// )
/// ```
class MonoListRow extends StatefulWidget {
  /// Makes a row that opens a page.
  const MonoListRow.link({
    super.key,
    this.variant = MonoListRowVariant.plain,
    this.start,
    required this.title,
    this.text,
    this.code = false,
    this.value,
    this.badge,
    this._chevron,
    required this.onPressed,
    this.disabledReason,
    this.focusNode,
    this.autofocus = false,
  }) : _role = PressRole.link;

  /// Makes a row that opens a surface of the same screen, or that starts an action.
  const MonoListRow.button({
    super.key,
    this.variant = MonoListRowVariant.plain,
    this.start,
    required this.title,
    this.text,
    this.code = false,
    this.value,
    this.badge,
    this._chevron,
    required this.onPressed,
    this.disabledReason,
    this.focusNode,
    this.autofocus = false,
  }) : _role = PressRole.button;

  /// The look.
  final MonoListRowVariant variant;

  /// An avatar, an image, or an icon at the start side. A screen reader does not read it.
  final Widget? start;

  /// The name of the item.
  final String title;

  /// The second line, for example the number of the order.
  final String? text;

  /// True: [text] is an identifier, and it has the code font.
  final bool code;

  /// The most important value of the item, for example the total. It goes below the texts when they get too little space.
  final String? value;

  /// The status of the item, below the value.
  final MonoBadge? badge;

  /// The action. Null disables the row. It stays in the focus order.
  final VoidCallback? onPressed;

  /// The cause of the disabled state for a screen reader. Also show it on the screen, for example as [text].
  final String? disabledReason;

  /// The focus of the row.
  final FocusNode? focusNode;

  /// True gives the focus to the row when it comes on the page.
  final bool autofocus;

  final PressRole _role;
  final bool? _chevron;

  /// True when the row has the sign that it opens something. The default is true for the outline.
  bool get chevron => _chevron ?? variant == MonoListRowVariant.outline;

  @override
  State<MonoListRow> createState() => _MonoListRowState();
}

class _MonoListRowState extends State<MonoListRow> {
  InheritedElement? _list;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _list = ListScope.of(context);
  }

  bool _isRowOfList(FocusNode node) {
    final place = node.context!;
    return place.findAncestorWidgetOfExactType<MonoListRow>() != null && ListScope.of(place) == _list;
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value == null ? null : withTrueMinus(widget.value!);
    return FocusAfter(
      accepts: _isRowOfList,
      child: Pressable(
        source: 'list-row',
        role: widget._role,
        onPressed: widget.onPressed,
        target: false,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        label: [
          for (final text in [widget.title, widget.text, value, widget.badge?.label])
            if (text != null && text.isNotEmpty) text,
        ].join(' '),
        hint: widget.onPressed == null ? widget.disabledReason : null,
        builder: (context, state) => RowMark(
          isOutline: widget.variant == MonoListRowVariant.outline,
          child: _Look(row: widget, value: value, state: state),
        ),
      ),
    );
  }
}

class _Look extends StatelessWidget {
  const _Look({required this.row, required this.value, required this.state});

  final MonoListRow row;
  final String? value;
  final PressState state;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = ListRowGeometry(mono);
    final isOutline = row.variant == MonoListRowVariant.outline;
    final isPressed = state.enabled && state.pressed;
    final isHovered = state.enabled && state.hovered;
    // The muted color has too little contrast on the pressed fill.
    final muted = isPressed ? color.fg2 : color.fgMuted;
    final fill = isPressed
        ? color.pressed
        : isHovered
        ? color.hover
        : null;
    final radius = isOutline ? mono.radius.lg : 0.0;
    final padding = isOutline
        ? EdgeInsets.symmetric(horizontal: geometry.outlinePaddingInline, vertical: geometry.outlinePaddingBlock)
        : (ListScope.outOf(context) ?? EdgeInsetsDirectional.symmetric(horizontal: geometry.paddingInline)).add(
            EdgeInsets.symmetric(vertical: geometry.paddingBlock),
          );
    final minHeight = isOutline ? geometry.outlineMinHeight : geometry.minHeight;
    final start = row.start;
    final content = Row(
      spacing: geometry.gap,
      children: [
        if (start != null)
          ExcludeSemantics(
            child: DefaultTextStyle.merge(
              style: TextStyle(color: color.fg2),
              child: IconSize(size: mono.size.iconNav, child: start),
            ),
          ),
        Expanded(
          child: FitRow(
            gap: geometry.gap,
            runGap: geometry.endGap,
            textNeedsThird: true,
            endAlignment: AlignmentDirectional.centerEnd,
            text: _texts(context, geometry, muted),
            end: _end(context, geometry),
          ),
        ),
        if (row.chevron) MonoIcon(MonoIcons.chevronRight, size: geometry.chevronSize, color: muted),
      ],
    );
    return SmoothOpacity(
      opacity: state.enabled ? 1 : mono.opacity.disabled,
      child: FocusRing(
        show: state.ring,
        radius: radius,
        form: isOutline ? FocusRingForm.outside : FocusRingForm.inside,
        child: SmoothBox(
          decoration: BoxDecoration(
            color: fill ?? (isOutline ? color.surface : color.hover.withValues(alpha: 0)),
            borderRadius: BorderRadius.circular(radius),
            border: isOutline ? Border.all(color: color.line, width: geometry.outlineBorder) : null,
          ),
          child: TintedArea(
            tinted: fill != null,
            child: Padding(
              padding: padding,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight - padding.vertical),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _texts(BuildContext context, ListRowGeometry geometry, Color muted) {
    final text = row.text;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: geometry.textGap,
      children: [
        DirectedText(
          row.title,
          align: TextAlign.start,
          style: textStyleOf(context, MonoTextSize.body, color: context.mono.color.fg),
        ),
        if (text != null && text.isNotEmpty)
          DirectedText(
            text,
            align: TextAlign.start,
            style: textStyleOf(context, MonoTextSize.caption, color: muted, code: row.code),
          ),
      ],
    );
  }

  Widget? _end(BuildContext context, ListRowGeometry geometry) {
    final mono = context.mono;
    final value = this.value;
    final hasValue = value != null && value.isNotEmpty;
    if (!hasValue && row.badge == null) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: geometry.endGap,
      children: [
        if (hasValue)
          PlainCopy(
            child: WholeNumber(
              child: DirectedText(
                isolate(keptTogether(value)),
                align: TextAlign.start,
                style: textStyleOf(
                  context,
                  MonoTextSize.body,
                  color: mono.color.fgStrong,
                  weight: mono.fontWeight.strong,
                  tabular: true,
                ),
              ),
            ),
          ),
        ?row.badge,
      ],
    );
  }
}

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/focus_ring.dart';
import '../../base/focus_spot.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/direction.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'breadcrumb_label.dart';
import 'breadcrumb_row.dart';

/// One level of a [MonoBreadcrumb].
@immutable
class MonoBreadcrumbItem {
  /// Makes a level. The last item of a breadcrumb is the current page, and it does not use [onPressed].
  const MonoBreadcrumbItem({required this.label, this.icon, this.onPressed, this.isAction = false});

  /// The name of the level or of the page, for example "Orders".
  final String label;

  /// An icon before the label. A screen reader does not read it.
  final Widget? icon;

  /// Opens the level. The moment press comes first. A level with no action is a text: it is not a link, and it does not get the
  /// focus.
  final VoidCallback? onPressed;

  /// True when [onPressed] starts an action and opens no page. A screen reader then calls the level a button, and not a link.
  final bool isAction;
}

/// The path from the area to the page, in the app bar of a wide window.
///
/// It stays on one line. In a narrow bar, the levels become shorter before the current page. In the layout of a phone, use an
/// app bar with Back.
///
/// ```dart
/// MonoAppBar.header(
///   child: MonoBreadcrumb(
///     items: [
///       MonoBreadcrumbItem(label: 'Sales', onPressed: openSales),
///       const MonoBreadcrumbItem(label: 'Overview'),
///     ],
///   ),
/// )
/// ```
class MonoBreadcrumb extends StatefulWidget {
  /// Makes the path.
  const MonoBreadcrumb({super.key, required this.items, this.label});

  /// The levels, from the area to the page. The last one is the current page.
  final List<MonoBreadcrumbItem> items;

  /// The name for a screen reader. The default is "Breadcrumb".
  final String? label;

  @override
  State<MonoBreadcrumb> createState() => _MonoBreadcrumbState();
}

class _MonoBreadcrumbState extends State<MonoBreadcrumb> {
  final FocusNode _area = FocusNode(debugLabel: 'breadcrumb', canRequestFocus: false, skipTraversal: true);
  final FocusNode _page = FocusNode(debugLabel: 'breadcrumb page', skipTraversal: true);

  @override
  void didUpdateWidget(MonoBreadcrumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_area.hasFocus) return;
    final focused = FocusManager.instance.primaryFocus;
    // A level with the focus goes away when it becomes the page, or when it has no action now. The page then gets the focus.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !(focused?.context?.mounted ?? false)) _page.requestFocus();
    });
  }

  @override
  void dispose() {
    _area.dispose();
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = BreadcrumbGeometry(mono);
    final words = MonoLocalizations.of(context);
    final items = widget.items;
    double frame(MonoBreadcrumbItem item) =>
        2 * geometry.paddingInline + (item.icon == null ? 0 : mono.size.icon + geometry.iconGap);
    return Semantics(
      role: SemanticsRole.navigation,
      container: true,
      explicitChildNodes: true,
      label: widget.label ?? words.breadcrumbLabel,
      child: Semantics(
        role: SemanticsRole.list,
        container: true,
        explicitChildNodes: true,
        child: Focus(
          focusNode: _area,
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          child: BreadcrumbRow(
            separatorWidth: geometry.separatorWidth,
            minText: _minTextOf(context),
            minTarget: mono.size.targetMin,
            frames: [for (final item in items) frame(item)],
            starts: [for (final item in items) _startOf(context, item.label)],
            children: [
              for (final (index, item) in items.indexed)
                Semantics(
                  // A level can get its name later, and it keeps the focus.
                  key: ValueKey(index),
                  role: SemanticsRole.listItem,
                  container: true,
                  explicitChildNodes: true,
                  child: index == items.length - 1
                      ? _Page(item: item, focusNode: _page)
                      : item.onPressed == null
                      ? _Crumb(item: item, color: mono.color.fgMuted)
                      : _Level(item: item),
                ),
              for (var index = 1; index < items.length; index++)
                ExcludeSemantics(
                  child: Text(
                    '/',
                    textAlign: TextAlign.center,
                    style: textStyleOf(context, MonoTextSize.body, color: mono.color.fgFaint),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The width of the text that shows the start of a name: a letter and an ellipsis. It grows with the text size of the user.
double _minTextOf(BuildContext context) => BreadcrumbGeometry(context.mono).levelMinText * textFactorOf(context);

/// The smallest width that shows the first letter of [label] and an ellipsis.
double _startOf(BuildContext context, String label) {
  final first = label.characters.take(1).string;
  final style = shownStyleOf(context, textStyleOf(context, MonoTextSize.body));
  final painter = TextPainter(
    text: TextSpan(text: '$first\u2026', style: style),
    textDirection: directionOf(label),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  var width = painter.width.ceilToDouble();
  // The layout of a short name can need some pixels more than its letters.
  painter
    ..text = TextSpan(text: label, style: style)
    ..ellipsis = '\u2026';
  final start = TextSelection(baseOffset: 0, extentOffset: first.length);
  for (final most = width * 1.25; width < most; width++) {
    painter.layout(maxWidth: width);
    if (painter.getBoxesForSelection(start).isNotEmpty) break;
  }
  painter.dispose();
  return width;
}

/// The icon and the name of a level.
class _Crumb extends StatelessWidget {
  const _Crumb({required this.item, required this.color});

  final MonoBreadcrumbItem item;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = BreadcrumbGeometry(mono);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: geometry.paddingInline, vertical: geometry.paddingBlock),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.iconGap,
        children: [
          if (item.icon case final icon?)
            ExcludeSemantics(
              child: DefaultTextStyle.merge(
                style: TextStyle(color: color),
                child: SizedBox.square(
                  dimension: mono.size.icon,
                  child: IconSize(size: mono.size.icon, child: icon),
                ),
              ),
            ),
          Flexible(
            child: BreadcrumbLabel(
              item.label,
              minWidth: _minTextOf(context),
              style: textStyleOf(context, MonoTextSize.body, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _Level extends StatelessWidget {
  const _Level({required this.item});

  final MonoBreadcrumbItem item;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final radius = mono.radius.sm;
    return Pressable(
      source: 'breadcrumb',
      role: item.isAction ? PressRole.button : PressRole.link,
      label: item.label,
      onPressed: item.onPressed,
      builder: (context, state) {
        final isActive = state.hovered || state.pressed;
        final fill = state.pressed
            ? mono.color.pressed
            : state.hovered
            ? mono.color.hover
            : mono.color.hover.withValues(alpha: 0);
        return FocusRing(
          show: state.ring,
          radius: radius,
          child: SmoothBox(
            decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(radius)),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: mono.size.targetMin),
              child: Smooth<Color>(
                value: isActive ? mono.color.fg : mono.color.fgMuted,
                lerp: Color.lerp,
                builder: (context, color, _) => _Crumb(item: item, color: color),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The current page: a text. It gets the focus only when the level with the focus becomes the page.
class _Page extends StatelessWidget {
  const _Page({required this.item, required this.focusNode});

  final MonoBreadcrumbItem item;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) => FocusSpot(
    focusNode: focusNode,
    radius: context.mono.radius.sm,
    label: joinSpoken(context, [item.label, MonoLocalizations.of(context).breadcrumbCurrent]),
    child: _Crumb(item: item, color: context.mono.color.fg),
  );
}

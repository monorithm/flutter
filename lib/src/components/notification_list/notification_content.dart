import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/clock.dart';
import '../../base/count.dart';
import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/focus_ring.dart';
import '../../base/list_motion.dart';
import '../../base/pressable.dart';
import '../../base/skeleton.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../empty_state/empty_state.dart';
import '../segmented_control/segmented_control.dart';
import 'notification.dart';
import 'notification_parts.dart';
import 'notification_row.dart';
import 'recent_time.dart';

/// The largest number that the bell and the filter show.
const int notificationCountMax = 9;

/// The parts that the list on a page and the list of the bell share.
class NotificationContent extends StatefulWidget {
  /// Makes the header, the filter, the notifications, and See all.
  const NotificationContent({
    super.key,
    required this.title,
    required this.groups,
    required this.unread,
    required this.onOpen,
    required this.onMarkRead,
    required this.onMarkAllRead,
    required this.onFilterChanged,
    required this.clock,
    required this.headingLevel,
    this.onSeeAll,
    this.close,
    this.maxHeight = double.infinity,
    this.fills = false,
    this.blockFilter,
  });

  /// The name of the list.
  final String title;

  /// The notifications with one for each id. Null while the app gets the first list.
  final List<MonoNotificationGroup>? groups;

  /// The number of all unread notifications.
  final int unread;

  /// Opens a notification.
  final ValueChanged<MonoNotification> onOpen;

  /// Marks one notification as read.
  final ValueChanged<MonoNotification>? onMarkRead;

  /// Marks each notification as read.
  final VoidCallback? onMarkAllRead;

  /// Tells the new filter.
  final ValueChanged<MonoNotificationFilter>? onFilterChanged;

  /// Gives the current time of the app, or null for the clock of the device.
  final DateTime Function()? clock;

  /// The level of the title.
  final int headingLevel;

  /// Opens the full page.
  final VoidCallback? onSeeAll;

  /// The close button of the full screen.
  final Widget? close;

  /// The maximum height of the part that scrolls.
  final double maxHeight;

  /// True: the content takes the height of its container.
  final bool fills;

  /// True: the filter has the full width. Null follows the window.
  final bool? blockFilter;

  @override
  State<NotificationContent> createState() => _NotificationContentState();
}

class _NotificationContentState extends State<NotificationContent> {
  final FocusNode _filterNode = FocusNode(debugLabel: 'notification filter', skipTraversal: true);
  final NotificationScroll _scroll = NotificationScroll();
  MonoNotificationFilter _filter = MonoNotificationFilter.all;

  /// The notifications that the user opened. They stay in the filter Unread until the filter changes.
  Set<String> _opened = const {};

  /// The rows by the id of their notification.
  final Map<String, _RowState> _rows = {};

  @override
  void didUpdateWidget(NotificationContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    _keepFocus(_idsOf(_shownOf(oldWidget.groups)), _idsOf(_shownOf(widget.groups)));
  }

  @override
  void dispose() {
    _filterNode.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The notification with the focus can go away: the next one gets the focus, or the previous one, or the filter.
  void _keepFocus(List<String> old, List<String> ids) {
    final focused = old.indexWhere((id) => _rows[id]?.node.hasFocus ?? false);
    if (focused < 0 || ids.contains(old[focused])) return;
    final next = [...old.skip(focused + 1), ...old.take(focused).toList().reversed].where(ids.contains).firstOrNull;
    final rows = {for (final row in _rows.values) row.node};
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // The app can move the focus at the same time.
      final now = FocusManager.instance.primaryFocus;
      if (!mounted || (now != null && now is! FocusScopeNode && !rows.contains(now))) return;
      (_rows[next]?.node ?? _filterNode).requestFocus();
    });
  }

  List<MonoNotificationGroup>? _shownOf(List<MonoNotificationGroup>? groups) {
    if (groups == null) return null;
    bool shows(MonoNotification item) =>
        _filter == MonoNotificationFilter.all || item.unread || _opened.contains(item.id);
    return [
      for (final group in groups)
        if (group.items.any(shows)) MonoNotificationGroup(label: group.label, items: group.items.where(shows).toList()),
    ];
  }

  void _open(MonoNotification item) {
    setState(() => _opened = {..._opened, item.id});
    widget.onOpen(item);
  }

  void _markRead(MonoNotification item) {
    setState(() => _opened = {..._opened, item.id});
    widget.onMarkRead!(item);
  }

  void _markAll() {
    setState(() => _opened = const {});
    widget.onMarkAllRead!();
  }

  void _changeFilter(MonoNotificationFilter filter) {
    setState(() {
      _filter = filter;
      _opened = const {};
    });
    widget.onFilterChanged?.call(filter);
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = NotificationListGeometry(mono);
    final words = MonoLocalizations.of(context);
    final shown = _shownOf(widget.groups);
    final line = SizedBox(
      height: geometry.lineWidth,
      child: ColoredBox(color: mono.color.lineSubtle),
    );
    Widget column(List<Widget> parts) =>
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: parts);
    final textHeight = _lineHeight(context, MonoTextSize.body) + _lineHeight(context, MonoTextSize.caption);
    return NotificationParts(
      scroll: _scroll,
      // Two notifications with a title of one line and no text.
      minHeight: 2 * (2 * geometry.itemPaddingBlock + math.max(geometry.iconSize, geometry.textsGap + textHeight)),
      maxHeight: widget.maxHeight,
      fills: widget.fills,
      top: column([
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            geometry.headerPaddingStart,
            geometry.headerPaddingTop,
            geometry.headerPaddingEnd,
            geometry.headerPaddingBottom,
          ),
          child: _header(context, words, geometry),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            geometry.filterPaddingInline,
            0,
            geometry.filterPaddingInline,
            geometry.filterPaddingBottom,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            heightFactor: 1,
            child: MonoSegmentedControl<MonoNotificationFilter>(
              label: words.notificationListFilter,
              focusNode: _filterNode,
              block: widget.blockFilter,
              segments: [
                MonoSegment(value: MonoNotificationFilter.all, label: words.notificationListAll),
                MonoSegment(
                  value: MonoNotificationFilter.unread,
                  label: widget.unread > 0
                      ? words.notificationListUnreadCount(countText(context, widget.unread, max: notificationCountMax))
                      : words.notificationListUnread,
                ),
              ],
              value: _filter,
              onChanged: _changeFilter,
            ),
          ),
        ),
        line,
      ]),
      area: _Area(
        // A new filter starts at the top of its list. The first list and the empty state show with no motion.
        key: ValueKey((_filter, shown?.isNotEmpty ?? false)),
        scroll: _scroll,
        groups: shown,
        empty: shown == null ? _shapes(context, words) : _empty(context, words),
        rows: _rows,
        clock: widget.clock,
        headingLevel: _nextLevel,
        onOpen: _open,
        onMarkRead: widget.onMarkRead == null ? null : _markRead,
      ),
      bottom: switch (widget.onSeeAll) {
        null => null,
        final onSeeAll => column([
          line,
          Padding(
            padding: EdgeInsets.all(geometry.footerPadding),
            child: _SeeAll(label: words.notificationListSeeAll, onPressed: onSeeAll),
          ),
        ]),
      },
    );
  }

  Widget _header(BuildContext context, MonoLocalizations words, NotificationListGeometry geometry) {
    final mono = context.mono;
    final mark = widget.onMarkAllRead == null
        ? null
        : MonoButton(
            variant: MonoButtonVariant.ghost,
            size: MonoButtonSize.sm,
            onPressed: widget.unread == 0 ? null : _markAll,
            disabledReason: widget.groups == null ? words.notificationListLoading : words.notificationListReadTitle,
            child: Text(words.notificationListMarkAllRead),
          );
    return FitRow(
      gap: geometry.headerGap,
      // With a long title, the actions go to a second line.
      textWraps: false,
      endAlignment: AlignmentDirectional.centerEnd,
      text: Semantics(
        header: true,
        headingLevel: widget.headingLevel,
        child: DirectedText(
          widget.title,
          style: textStyleOf(context, MonoTextSize.title3, color: mono.color.fgStrong, weight: mono.fontWeight.strong),
          textScaler: titleScalerOf(context),
        ),
      ),
      end: mark == null && widget.close == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: geometry.headerGap,
              children: [
                if (mark != null) Flexible(child: mark),
                ?widget.close,
              ],
            ),
    );
  }

  /// The level of the names below the title. The last level is 6.
  int get _nextLevel => math.min(widget.headingLevel + 1, 6);

  Widget _empty(BuildContext context, MonoLocalizations words) {
    final level = _nextLevel;
    if (_filter == MonoNotificationFilter.all) {
      return MonoEmptyState(
        icon: const MonoIcon(MonoIcons.bell),
        title: words.notificationListNoneTitle,
        text: words.notificationListNoneText,
        headingLevel: level,
      );
    }
    if (widget.unread > 0) {
      return MonoEmptyState(
        icon: const MonoIcon(MonoIcons.bell),
        title: words.notificationListPartTitle,
        text: words.notificationListPartText,
        headingLevel: level,
      );
    }
    return MonoEmptyState(
      icon: const MonoIcon(MonoIcons.success),
      title: words.notificationListReadTitle,
      text: words.notificationListReadText,
      headingLevel: level,
    );
  }

  /// The shapes of three notifications.
  Widget _shapes(BuildContext context, MonoLocalizations words) {
    final geometry = NotificationListGeometry(context.mono);
    // The shape has the height of the letters and not of the line: the space between two lines is only 2 px. The place of the
    // line keeps its height.
    Widget line(double part, MonoTextSize size) {
      final height = _lineHeight(context, size);
      final letters = MediaQuery.textScalerOf(context).scale(textStyleOf(context, size).fontSize!);
      return SizedBox(
        height: height,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: part,
            child: SkeletonShape(height: math.min(letters, height)),
          ),
        ),
      );
    }

    return SkeletonRegion(
      label: words.notificationListLoading,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var shape = 0; shape < 3; shape++)
            NotificationFrame(
              icon: SkeletonShape(width: geometry.iconSize, height: geometry.iconSize, radius: geometry.iconSize / 2),
              texts: [line(0.4, MonoTextSize.body), line(0.8, MonoTextSize.small)],
            ),
        ],
      ),
    );
  }
}

/// The height of one line of text.
double _lineHeight(BuildContext context, MonoTextSize size) => lineHeightOf(context, textStyleOf(context, size));

/// The action that opens the full page.
class _SeeAll extends StatelessWidget {
  const _SeeAll({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Pressable(
      source: 'notification-list',
      onPressed: onPressed,
      label: label,
      builder: (context, state) => FocusRing(
        show: state.ring,
        radius: mono.radius.md,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: state.pressed
                ? mono.color.pressed
                : state.hovered
                ? mono.color.selected
                : null,
            borderRadius: BorderRadius.circular(mono.radius.md),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: mono.size.controlMd),
            child: Center(
              heightFactor: 1,
              child: DirectedText(
                label,
                align: TextAlign.center,
                style: textStyleOf(context, MonoTextSize.body, color: mono.color.fg),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

List<String> _idsOf(List<MonoNotificationGroup>? groups) => [
  for (final group in groups ?? const <MonoNotificationGroup>[])
    for (final item in group.items) item.id,
];

/// The notifications in their scroll view.
class _Area extends StatefulWidget {
  const _Area({
    super.key,
    required this.scroll,
    required this.groups,
    required this.empty,
    required this.rows,
    required this.clock,
    required this.headingLevel,
    required this.onOpen,
    required this.onMarkRead,
  });

  final NotificationScroll scroll;
  final List<MonoNotificationGroup>? groups;

  /// The content with no notification.
  final Widget empty;

  /// The rows by the id of their notification.
  final Map<String, _RowState> rows;
  final DateTime Function()? clock;
  final int headingLevel;
  final ValueChanged<MonoNotification> onOpen;
  final ValueChanged<MonoNotification>? onMarkRead;

  @override
  State<_Area> createState() => _AreaState();
}

class _AreaState extends State<_Area> {
  /// The number of notifications that the area adds at one time. A long list then opens in one frame.
  static const int _step = 40;

  final ScrollController _scroll = ScrollController();
  int _limit = _step;

  @override
  void initState() {
    super.initState();
    widget.scroll.area = _scroll..addListener(_onScroll);
    widget.scroll.all.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(_Area oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = _idsOf(oldWidget.groups).take(_limit).toList();
    final ids = _idsOf(widget.groups);
    // The notifications that show stay, also when new ones come before them.
    final last = ids.lastIndexWhere(old.toSet().contains) + 1;
    if (last > _limit) _limit = last;
  }

  @override
  void dispose() {
    widget.scroll.all.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  /// Adds more notifications when the user comes near the end.
  void _onScroll() {
    final position = widget.scroll.list?.position;
    if (position == null || position.extentAfter > 2 * position.viewportDimension) return;
    if (_idsOf(widget.groups).length > _limit) setState(() => _limit += _step);
  }

  @override
  Widget build(BuildContext context) {
    final geometry = NotificationListGeometry(context.mono);
    final groups = widget.groups;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _onScroll();
        return false;
      },
      child: SingleChildScrollView(
        controller: _scroll,
        padding: EdgeInsets.only(bottom: geometry.scrollPaddingBottom),
        child: groups == null || groups.isEmpty
            ? widget.empty
            : NowBuilder(
                clock: widget.clock,
                builder: (context, now) => ListMotion(
                  scroll: () => widget.scroll.list,
                  distance: geometry.arrivalDistance,
                  items: _items(context, groups, now),
                ),
              ),
      ),
    );
  }

  List<MotionItem> _items(BuildContext context, List<MonoNotificationGroup> groups, DateTime now) {
    final items = <MotionItem>[];
    var free = _limit;
    for (final group in groups) {
      if (free <= 0) break;
      items.add(
        MotionItem.name(
          group: group.label,
          child: _GroupName(group.label, level: widget.headingLevel),
        ),
      );
      for (final item in group.items.take(free)) {
        items.add(
          MotionItem(
            id: item.id,
            group: group.label,
            child: _Row(
              area: widget,
              item: item,
              time: item.timeText ?? formatMonoRecentTime(context, item.time, dayOnly: item.dayOnly, now: now),
            ),
          ),
        );
      }
      free -= group.items.length;
    }
    return items;
  }
}

class _GroupName extends StatelessWidget {
  const _GroupName(this.label, {required this.level});

  final String label;
  final int level;

  @override
  Widget build(BuildContext context) {
    final geometry = NotificationListGeometry(context.mono);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        geometry.groupLabelPaddingInline,
        geometry.groupLabelPaddingTop,
        geometry.groupLabelPaddingInline,
        geometry.groupLabelPaddingBottom,
      ),
      child: Semantics(
        header: true,
        headingLevel: level,
        child: DirectedText(
          label,
          style: textStyleOf(context, MonoTextSize.caption, color: context.mono.color.fgMuted),
        ),
      ),
    );
  }
}

/// A row with its focus. The area finds it with the id of the notification.
class _Row extends StatefulWidget {
  const _Row({required this.area, required this.item, required this.time});

  final _Area area;
  final MonoNotification item;
  final String time;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  final FocusNode node = FocusNode(debugLabel: 'notification');
  late final Map<String, _RowState> _rows = widget.area.rows;

  @override
  void initState() {
    super.initState();
    _rows[widget.item.id] = this;
  }

  @override
  void dispose() {
    if (_rows[widget.item.id] == this) _rows.remove(widget.item.id);
    node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onMarkRead = widget.area.onMarkRead;
    return NotificationRow(
      item: widget.item,
      time: widget.time,
      focusNode: node,
      onOpen: () => widget.area.onOpen(widget.item),
      onMarkRead: onMarkRead == null ? null : () => onMarkRead(widget.item),
    );
  }
}

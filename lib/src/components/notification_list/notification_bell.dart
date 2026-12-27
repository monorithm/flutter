import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/anchored_surface.dart';
import '../../base/full_screen.dart';
import '../../base/popup_host.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../badge/badge.dart';
import '../button/button_look.dart';
import '../icon_button/icon_button.dart';
import 'notification.dart';
import 'notification_announcer.dart';
import 'notification_content.dart';

/// The bell with the number of the unread notifications. It opens the list: next to the bell, or in the full window of a
/// phone.
///
/// - The list keeps its container while it is open. Back, Escape, and the close button of a phone close it.
/// - The notifications scroll between the filter and See all. In a low window or with large text, all parts scroll together.
/// - At the open, the focus goes to the list and not to a control. At the close, it goes back to the bell. When [onOpen]
///   opens a dialog or a page, the focus stays there.
/// - A screen reader also tells a notification that arrives while the list is closed.
///
/// ```dart
/// MonoNotificationBell(
///   groups: groups,
///   onOpen: (notification) => _open(notification.id),
///   onMarkAllRead: _markAllRead,
///   onSeeAll: () => Navigator.of(context).pushNamed('/notifications'),
/// )
/// ```
class MonoNotificationBell extends StatefulWidget {
  /// Makes the bell.
  const MonoNotificationBell({
    super.key,
    required this.groups,
    required this.onOpen,
    this.onMarkRead,
    this.onMarkAllRead,
    this.onSeeAll,
    this.unreadCount,
    this.onFilterChanged,
    this.title,
    this.clock,
    this.controller,
    this.onOpenChanged,
    this.focusNode,
  });

  /// The notifications in groups, the newest first. Give null while the app gets the first list, also after a different user
  /// signs in: the list then shows that it loads, and a screen reader tells nothing about the first list.
  final List<MonoNotificationGroup>? groups;

  /// Called at the press on a notification, after the list closes. Mark it as read, and open the related page.
  final ValueChanged<MonoNotification> onOpen;

  /// Marks one notification as read, for a swipe. Null: there is no swipe.
  final ValueChanged<MonoNotification>? onMarkRead;

  /// Marks each notification as read. Null: the action does not show.
  final VoidCallback? onMarkAllRead;

  /// Opens the full page of the notifications, after the list closes. Null: the action See all does not show.
  final VoidCallback? onSeeAll;

  /// The number of all unread notifications, if [groups] has only a part of them. The default is the number in [groups].
  final int? unreadCount;

  /// Called when the user changes the filter, for example to get more unread notifications from the server.
  final ValueChanged<MonoNotificationFilter>? onFilterChanged;

  /// The name of the list and of the bell. The default is "Notifications" in the language of the app.
  final String? title;

  /// Gives the current time, for example the time of your server. The list reads it at each full minute. Null reads the clock of
  /// the device. A test gives a time that does not change: `() => DateTime(2026, 10, 24, 12)`.
  final DateTime Function()? clock;

  /// Opens and closes the list from a different place.
  final MonoOverlayController? controller;

  /// Tells that the list opened or closed. The moments open and close come first.
  ///
  /// It also tells the close when the app removes the bell while the list is open, for example together with its page.
  final ValueChanged<bool>? onOpenChanged;

  /// The focus of the bell.
  final FocusNode? focusNode;

  @override
  State<MonoNotificationBell> createState() => _MonoNotificationBellState();
}

class _MonoNotificationBellState extends State<MonoNotificationBell> {
  final GlobalKey<PopupHostState> _host = GlobalKey();
  final FocusNode _surface = FocusNode(debugLabel: 'notifications', skipTraversal: true);
  final MonoOverlayController _popup = MonoOverlayController();
  final MonoOverlayController _screen = MonoOverlayController();
  MonoOverlayController? _own;
  List<State> _around = const [];
  bool _open = false;
  bool _fills = false;
  bool _wantsScreen = false;

  MonoOverlayController get _controller => widget.controller ?? (_own ??= MonoOverlayController());

  @override
  void initState() {
    super.initState();
    _listen();
    _popup.addListener(_closed);
    _screen.addListener(_closed);
    if (_controller.isOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _wantsScreen = MonoWindow.of(context).opensSheets;
  }

  @override
  void didUpdateWidget(MonoNotificationBell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    (oldWidget.controller ?? _own)?.removeListener(_changed);
    _own?.dispose();
    // With no controller of the app, an open list stays open.
    _own = widget.controller == null ? MonoOverlayController(isOpen: _open) : null;
    _listen();
    _changed();
  }

  void _listen() {
    _controller.addListener(_changed);
    hostSurface(_controller, this);
  }

  @override
  void deactivate() {
    if (_open) _around = statesAround(context);
    super.deactivate();
  }

  @override
  void dispose() {
    _controller.removeListener(_changed);
    if (_open) leaveSurface(_controller, this, around: _around, onClose: () => widget.onOpenChanged?.call(false));
    _own?.dispose();
    _popup.dispose();
    _screen.dispose();
    disposeAfterFrame(_surface);
    super.dispose();
  }

  void _changed() {
    if (!mounted || _open == _controller.isOpen) return;
    // The app can give an open controller during a build. An overlay does not change then.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      return SchedulerBinding.instance.addPostFrameCallback((_) => _changed());
    }
    _open = _controller.isOpen;
    if (_open) {
      _fills = _wantsScreen;
      // The full screen gives the focus back to the control that has it at the open. A finger does not give it to the bell.
      if (_fills) _host.currentState?.focusTrigger();
      (_fills ? _screen : _popup).open();
    } else {
      _popup.close();
      _screen.close();
    }
    widget.onOpenChanged?.call(_open);
  }

  void _closed() {
    if (_open && !(_fills ? _screen : _popup).isOpen) _controller.close();
  }

  /// Closes the list, gives the focus back to the bell, and then calls [action]. Thus a page or a dialog that [action] opens
  /// keeps the focus.
  void _closeThen(VoidCallback action) {
    if (!_fills) return _host.currentState!.closeThen(action);
    _controller.close();
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        FocusManager.instance.applyFocusChangesIfNeeded();
        action();
      })
      ..ensureVisualUpdate();
  }

  Widget _content(BuildContext context, {required bool fills}) {
    final words = MonoLocalizations.of(context);
    final groups = widget.groups == null ? null : uniqueGroups(widget.groups!);
    return Focus(
      focusNode: _surface,
      includeSemantics: false,
      child: NotificationContent(
        title: _title(context),
        groups: groups,
        unread: widget.unreadCount ?? unreadIn(groups),
        onOpen: (item) => _closeThen(() => widget.onOpen(item)),
        onMarkRead: widget.onMarkRead,
        onMarkAllRead: widget.onMarkAllRead,
        onSeeAll: widget.onSeeAll == null ? null : () => _closeThen(() => widget.onSeeAll?.call()),
        onFilterChanged: widget.onFilterChanged,
        clock: widget.clock,
        headingLevel: 2,
        fills: fills,
        blockFilter: fills,
        maxHeight: fills ? double.infinity : NotificationListGeometry(context.mono).scrollMaxHeight,
        close: fills
            ? MonoIconButton(
                label: words.notificationListClose,
                icon: const MonoIcon(MonoIcons.close),
                onPressed: _controller.close,
              )
            : null,
      ),
    );
  }

  String _title(BuildContext context) => widget.title ?? MonoLocalizations.of(context).notificationListTitle;

  Widget _buildPopup(BuildContext context) {
    final mono = context.mono;
    final radius = BorderRadius.circular(mono.radius.lg);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      scopesRoute: true,
      namesRoute: true,
      role: SemanticsRole.dialog,
      label: _title(context),
      child: DecoratedBox(
        decoration: BoxDecoration(color: mono.color.raised, borderRadius: radius, boxShadow: mono.shadow.overlay),
        child: ClipRRect(borderRadius: radius, child: _content(context, fills: false)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = PopoverGeometry(mono);
    final groups = widget.groups == null ? null : uniqueGroups(widget.groups!);
    final unread = widget.unreadCount ?? unreadIn(groups);
    final title = _title(context);
    final words = MonoLocalizations.of(context);
    final name = unread > 0 ? words.notificationListBell(title, MonoFormats.of(context).number(unread), unread) : title;
    return NotificationAnnouncer(
      groups: groups,
      child: ControlledScreen(
        controller: _screen,
        source: 'notification-list',
        label: title,
        initialFocusNode: _surface,
        builder: (context) => _content(context, fills: true),
        child: PopupHost(
          key: _host,
          controller: _popup,
          source: 'notification-list',
          label: title,
          container: MonoOverlayContainer.popover,
          align: SurfaceAlign.end,
          gap: geometry.surfaceOffset,
          minWidth: geometry.surfaceWidthLarge,
          maxWidth: geometry.surfaceWidthLarge,
          initialFocusNode: _surface,
          surface: _buildPopup,
          sheet: (_) => throw StateError('The list has no sheet'),
          builder: (context, _) => Stack(
            clipBehavior: Clip.none,
            children: [
              MonoIconButton(
                label: name,
                icon: const MonoIcon(MonoIcons.bell),
                focusNode: widget.focusNode,
                onPressed: _controller.toggle,
              ),
              if (unread > 0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomSingleChildLayout(
                      delegate: _CountPlace(
                        geometry: NotificationListGeometry(mono),
                        button: buttonHeight(mono, MonoButtonSize.md),
                        direction: Directionality.of(context),
                      ),
                      child: _Count(unread),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The count with its ring. The name of the bell has the number, thus a screen reader does not read the count.
class _Count extends StatelessWidget {
  const _Count(this.value);

  final int value;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        shadows: [BoxShadow(color: mono.color.bg, spreadRadius: NotificationListGeometry(mono).countRing)],
      ),
      child: MonoBadgeCount(value, decorative: true),
    );
  }
}

/// The place of the count: at the top end corner of the bell. A wide count grows to the start side, thus it goes out of the
/// bell by 6 px or less.
class _CountPlace extends SingleChildLayoutDelegate {
  const _CountPlace({required this.geometry, required this.button, required this.direction});

  final NotificationListGeometry geometry;
  final double button;
  final TextDirection direction;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => const BoxConstraints();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final middle = size.width / 2;
    final start = math.min(
      middle + geometry.countOffset,
      middle + button / 2 + geometry.countOverhang - childSize.width,
    );
    return Offset(
      direction == TextDirection.ltr ? start : size.width - start - childSize.width,
      size.height / 2 - childSize.height,
    );
  }

  @override
  bool shouldRelayout(_CountPlace oldDelegate) => button != oldDelegate.button || direction != oldDelegate.direction;
}

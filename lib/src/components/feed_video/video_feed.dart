import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../theme/mono_theme.dart';
import 'feed_areas.dart';

/// A feed of videos: one post at a time. A scroll stops at a post, and the up and down arrow keys go to the previous post and
/// to the next post.
///
/// The feed fills its place. Only the post in view and the post at each side of it are there, thus a long list needs no more
/// memory. Give each post a key: the feed then stays at its post when the app adds posts before it.
///
/// ```dart
/// MonoVideoFeed(
///   label: 'For you',
///   onIndexChanged: loadMore,
///   children: [for (final post in posts) PostVideo(key: ValueKey(post.id), post: post)],
/// )
/// ```
class MonoVideoFeed extends StatefulWidget {
  /// Makes a feed with the name [label].
  const MonoVideoFeed({
    super.key,
    required this.label,
    this.initialIndex = 0,
    this.onIndexChanged,
    this.focusNode,
    this.autofocus = false,
    required this.children,
  }) : assert(initialIndex >= 0, 'MonoVideoFeed: the initial index must be 0 or more.');

  /// The name for a screen reader.
  final String label;

  /// The position of the first post that shows, from 0.
  final int initialIndex;

  /// Called at the end of a scroll with the position of the new post, from 0. It also comes when the app adds or removes posts
  /// before the post in view: the position is then new, but the post is the same.
  final ValueChanged<int>? onIndexChanged;

  /// The focus of the feed. With the focus, the arrow keys operate the feed immediately.
  final FocusNode? focusNode;

  /// True: the feed takes the focus when it opens.
  final bool autofocus;

  /// The posts. Each one has a `MonoFeedVideo`.
  final List<Widget> children;

  @override
  State<MonoVideoFeed> createState() => _MonoVideoFeedState();
}

class _MonoVideoFeedState extends State<MonoVideoFeed> with FocusRingState {
  final FeedPosts _posts = FeedPosts();
  late int _index = widget.initialIndex.clamp(0, math.max(0, widget.children.length - 1));
  late final PageController _pages = PageController(initialPage: _index);
  FocusNode? _ownNode;
  FocusNode? _watched;

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'video feed'));

  /// The post to which the feed moves. A second key counts from it.
  int? _goal;

  /// The post whose controls the Tab key uses. The other posts are out of view.
  late int _shown = _index;

  /// The part of a drag on a long text that the text did not use.
  double _rest = 0;

  /// One turn of a wheel sends more than one event.
  Timer? _wheel;
  static const Duration _wheelTurn = Duration(
    milliseconds: 120,
  ); // ignore-rule: a time between two events, not a motion

  @override
  void initState() {
    super.initState();
    _watch();
  }

  void _watch() {
    _watched?.removeListener(_onFocus);
    _watched = _node..addListener(_onFocus);
  }

  @override
  void didUpdateWidget(MonoVideoFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) _watch();
    final before = _index;
    final key = before < oldWidget.children.length ? oldWidget.children[before].key : null;
    final found = key == null ? -1 : widget.children.indexWhere((post) => post.key == key);
    final now = found >= 0 ? found : math.min(before, math.max(0, widget.children.length - 1));
    if (now == before) return;
    _shown = _index = now;
    _goal = null;
    if (_pages.hasClients) {
      final position = _pages.position;
      // The post stays at its place, thus this is not a scroll.
      position.correctPixels(position.pixels + (now - before) * position.viewportDimension);
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onIndexChanged?.call(_index);
    });
  }

  @override
  void dispose() {
    _watched?.removeListener(_onFocus);
    _ownNode?.dispose();
    _wheel?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _onFocus() => focusChanged(_node.hasPrimaryFocus);

  void _go(int step) {
    if (!_pages.hasClients) return;
    final from = _goal ?? _pages.page!.round();
    final next = from + step;
    if (next < 0 || next >= widget.children.length) return;
    // The focus goes with the post, thus Space operates the video in view, or tries again after a failure.
    if (_node.hasFocus && !_node.hasPrimaryFocus) _posts[next]?.takeFocus();
    if (reducedMotionOf(context)) return _pages.jumpToPage(next);
    _goal = next;
    setState(() => _shown = next);
    unawaited(
      _pages
          .animateToPage(
            next,
            duration: travelTime(context.mono, _pages.position.viewportDimension),
            curve: context.mono.easing.easeInOut,
          )
          .whenComplete(() {
            if (_goal == next) _goal = null;
          }),
    );
  }

  /// A text field and a control that uses the arrow keys keep them.
  static bool _usesArrows(FocusNode? node) => node?.context?.findAncestorStateOfType<EditableTextState>() != null;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.arrowDown => 1,
      _ => 0,
    };
    final keyboard = HardwareKeyboard.instance;
    if (step == 0 || event is KeyUpEvent) return KeyEventResult.ignored;
    if (keyboard.isAltPressed || keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    if (_usesArrows(FocusManager.instance.primaryFocus)) return KeyEventResult.ignored;
    if (event is KeyDownEvent) _go(step);
    return KeyEventResult.handled;
  }

  /// During a scroll, the posts take no pointer. The wheel then comes here.
  void _onWheelInScroll(PointerSignalEvent event) {
    if (_goal != null || _wheel != null) _onWheel(event);
  }

  void _onWheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (event) {
      if (_wheel == null && _goal == null) _go((event as PointerScrollEvent).scrollDelta.dy.sign.toInt());
      _wheel?.cancel();
      _wheel = Timer(_wheelTurn, () => _wheel = null);
    });
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification.depth > 0) return _onTextScroll(notification);
    if (notification is! ScrollEndNotification) return false;
    final index = _pages.page!.round();
    if (index != _shown) setState(() => _shown = index);
    if (index == _index) return false;
    _index = index;
    // The focus of a post that is not in view goes to the new post.
    if (_node.hasFocus && !_node.hasPrimaryFocus) _posts[index]?.takeFocus();
    widget.onIndexChanged?.call(index);
    return false;
  }

  /// A drag that goes past the end of a long text goes to the next post.
  bool _onTextScroll(ScrollNotification notification) {
    switch (notification) {
      case ScrollStartNotification():
        _rest = 0;
      case OverscrollNotification(:final overscroll, dragDetails: _?):
        _rest += overscroll;
      case ScrollEndNotification():
        final rest = _rest;
        _rest = 0;
        if (rest.abs() > context.mono.size.targetMin) _go(rest.sign.toInt());
      default:
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: widget.label,
    // The name and the focus are one node. The posts are in it.
    child: Focus(
      focusNode: _node,
      autofocus: widget.autofocus,
      onKeyEvent: _onKey,
      child: Semantics(
        explicitChildNodes: true,
        child: FocusRing(
          show: showsRing,
          radius: 0,
          form: FocusRingForm.inside,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PageView(
                    controller: _pages,
                    scrollDirection: Axis.vertical,
                    allowImplicitScrolling: true,
                    children: [
                      for (final (index, post) in widget.children.indexed)
                        FeedPlace(
                          key: post.key == null ? null : ValueKey(post.key),
                          feed: _posts,
                          index: index,
                          child: Focus(
                            canRequestFocus: false,
                            skipTraversal: true,
                            descendantsAreTraversable: index == _shown,
                            includeSemantics: false,
                            child: Listener(onPointerSignal: _onWheel, child: post),
                          ),
                        ),
                    ],
                  ),
                  Listener(behavior: HitTestBehavior.translucent, onPointerSignal: _onWheelInScroll),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

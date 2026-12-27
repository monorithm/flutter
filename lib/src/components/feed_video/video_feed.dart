import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../theme/mono_theme.dart';
import 'feed_areas.dart';

/// Moves a [MonoVideoFeed] to a post, for example to the first one after a second press on the tab of the feed.
///
/// ```dart
/// final feed = MonoVideoFeedController();
///
/// void showNew(List<Post> newPosts) {
///   setState(() => posts = [...newPosts, ...posts]);
///   feed.goTo(0);
/// }
/// ```
class MonoVideoFeedController extends ChangeNotifier {
  int? _target;

  /// Goes to the post at [index], from 0. It counts in the posts that the app gave last, also in the same function. With
  /// reduced motion, the post shows immediately. Before the feed is there, it is the first post that shows.
  void goTo(int index) {
    assert(index >= 0, 'MonoVideoFeedController: the index must be 0 or more.');
    _target = index;
    notifyListeners();
  }

  int? _take() {
    final target = _target;
    _target = null;
    return target;
  }
}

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
    this.controller,
    this.initialIndex = 0,
    this.onIndexChanged,
    this.focusNode,
    this.autofocus = false,
    required this.children,
  }) : assert(initialIndex >= 0, 'MonoVideoFeed: the initial index must be 0 or more.');

  /// The name for a screen reader.
  final String label;

  /// Goes to a post when the app wants it.
  final MonoVideoFeedController? controller;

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
  late int _index = _inRange(widget.controller?._take() ?? widget.initialIndex);
  late final PageController _pages = PageController(initialPage: _index);
  FocusNode? _ownNode;
  FocusNode? _watched;

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'video feed'));

  /// The post to which the feed moves. A second key counts from it.
  int? _goal;

  /// The post whose controls the Tab key uses. The other posts are out of view.
  late int _shown = _index;

  /// The focus was in a post, and the new post is not there yet. The feed has the focus until the end of the scroll.
  bool _keepsFocus = false;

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
    widget.controller?.addListener(_onController);
    _watch();
  }

  int _inRange(int index) => index.clamp(0, math.max(0, widget.children.length - 1));

  /// The app can give new posts at the same time. The feed has them after the frame.
  void _onController() {
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        final target = mounted ? widget.controller?._take() : null;
        if (target != null) _goTo(_inRange(target));
      })
      ..ensureVisualUpdate();
  }

  void _watch() {
    _watched?.removeListener(_onFocus);
    _watched = _node..addListener(_onFocus);
  }

  @override
  void didUpdateWidget(MonoVideoFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) _watch();
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onController);
      widget.controller?.addListener(_onController);
    }
    final goal = _goal;
    final before = _index;
    final now = _placeOf(before, oldWidget.children) ?? _inRange(before);
    if (now != before) {
      _shown = _index = now;
      if (_pages.hasClients) {
        final position = _pages.position;
        // The post stays at its place, thus this is not a scroll.
        position.correctPixels(position.pixels + (now - before) * position.viewportDimension);
      }
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onIndexChanged?.call(_index);
      });
    }
    if (goal == null) return;
    // The motion continues to the same post at its new place.
    final next = _placeOf(goal, oldWidget.children) ?? _inRange(goal + now - before);
    if (next == goal) return;
    _shown = _goal = next;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _goal == next) _moveTo(next);
    });
  }

  /// The new place of the post that was at [index] in [before], or null.
  int? _placeOf(int index, List<Widget> before) {
    final key = index < before.length ? before[index].key : null;
    final found = key == null ? -1 : widget.children.indexWhere((post) => post.key == key);
    return found < 0 ? null : found;
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onController);
    _watched?.removeListener(_onFocus);
    _ownNode?.dispose();
    _wheel?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _onFocus() => focusChanged(_node.hasPrimaryFocus && !_keepsFocus);

  /// True when [place] is on the feed. A popover of a post is above the feed: its keys and its scroll are not for the feed.
  bool _isOnFeed(BuildContext? place) {
    final feed = context.findRenderObject();
    var at = place?.findRenderObject();
    while (at != null && !identical(at, feed)) {
      at = at.parent;
    }
    return at != null;
  }

  /// The focus goes with the post, thus Space operates the video in view, or tries again after a failure.
  void _moveFocus(int index) {
    final isInPost = _node.hasFocus && !_node.hasPrimaryFocus && _isOnFeed(FocusManager.instance.primaryFocus?.context);
    if (!isInPost && !(_keepsFocus && _node.hasPrimaryFocus)) {
      _keepsFocus = false;
      return;
    }
    final post = _posts[index];
    _keepsFocus = post == null;
    post == null ? _node.requestFocus() : post.takeFocus();
  }

  void _go(int step) {
    if (!_pages.hasClients) return;
    final next = (_goal ?? _pages.page!.round()) + step;
    if (next >= 0 && next < widget.children.length) _moveTo(next);
  }

  void _goTo(int index) {
    if (!_pages.hasClients || widget.children.isEmpty || index == (_goal ?? _pages.page!.round())) return;
    final position = _pages.position;
    final way = index - position.pixels / position.viewportDimension;
    // The posts between do not load, and the post next to the new one does not start.
    if (way.abs() > 1 && !reducedMotionOf(context)) {
      position.correctPixels((index - way.sign / 2) * position.viewportDimension);
    }
    _moveTo(index);
  }

  void _moveTo(int next) {
    _moveFocus(next);
    if (reducedMotionOf(context)) {
      _goal = null;
      return _pages.jumpToPage(next);
    }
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
    final focused = FocusManager.instance.primaryFocus;
    if (_usesArrows(focused) || !_isOnFeed(focused?.context)) return KeyEventResult.ignored;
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
    if (index == _index) {
      if (_keepsFocus) _moveFocus(index);
      return false;
    }
    _index = index;
    // The focus of a post that is not in view goes to the new post.
    _moveFocus(index);
    widget.onIndexChanged?.call(index);
    return false;
  }

  /// A drag that goes past the end of a long text goes to the next post.
  bool _onTextScroll(ScrollNotification notification) {
    if (!_isOnFeed(notification.context)) return false;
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
                            child: _WholePost(
                              child: Listener(onPointerSignal: _onWheel, child: post),
                            ),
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

/// When a screen reader goes to an item of a post that is not in view, the full post comes into view, and not only the item.
class _WholePost extends SingleChildRenderObjectWidget {
  const _WholePost({super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWholePost();
}

class _RenderWholePost extends RenderProxyBox {
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease, // ignore-rule: the caller of the framework gives the motion
  }) => super.showOnScreen(rect: Offset.zero & size, duration: duration, curve: curve);
}

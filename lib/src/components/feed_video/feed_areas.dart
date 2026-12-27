import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The state of a video for the start and the stop.
enum FeedView {
  /// It is not the video in view.
  none,

  /// It is the video in view of its area, but a different area plays.
  shown,

  /// It plays.
  plays,
}

/// A feed, a surface above the page, or the page. Each area has one video in view: the video with the largest part in view.
class FeedArea {
  /// Makes the area of a feed or of a surface.
  FeedArea() : _isPage = false;

  FeedArea._ofPage() : _isPage = true;

  static final FeedArea _page = FeedArea._ofPage();
  static final Expando<FeedArea> _routes = Expando();

  /// The area of [route]. The first page of a navigator is the page, and each route above it is an area of its own.
  static FeedArea ofRoute(Route<Object?>? route) {
    if (route == null) return _page;
    return _routes[route] ??= route.isFirst ? FeedArea._ofPage() : FeedArea();
  }

  final bool _isPage;
  FeedVideoEntry? _video;

  /// The number of the turn in which a video came into view here, or in which the user pressed one. The page counts only a
  /// press.
  int _turn = 0;
}

/// One video on the screen.
class FeedVideoEntry {
  /// Tells [onView] the state of the video whose picture is [box].
  FeedVideoEntry({required this.box, required this.onView});

  /// The picture.
  final RenderBox? Function() box;

  /// Gets each change. It never comes while the tree changes.
  final void Function(FeedView view) onView;

  /// Its area.
  FeedArea area = FeedArea._page;

  /// False below a different page, and in a destination that does not show.
  bool isActive = true;

  double _part = 0;
  FeedView _view = FeedView.none;
}

/// Selects the one video that plays: in the feed or in the surface in which a video came into view last, or on the page when
/// there is none. Thus the video of a feed over the page plays, and the video below the feed stops.
class FeedAreas {
  FeedAreas._();

  /// The one object for all the videos of the app.
  static final FeedAreas instance = FeedAreas._();

  /// The part of a video that must be in view, from 0 to 1.
  static const double minPart = 0.6;

  final Set<FeedVideoEntry> _videos = {};
  int _turn = 0;
  bool _isWatching = false;
  bool _isHidden = false;
  AppLifecycleListener? _app;

  /// The video that the user selected with a press. It stays the video in view while the same part of it is in view.
  ({FeedVideoEntry video, double floor})? _chosen;

  /// Watches [video].
  void add(FeedVideoEntry video) {
    _videos.add(video);
    _app ??= AppLifecycleListener(onHide: () => _show(false), onShow: () => _show(true));
    if (_isWatching) return;
    _isWatching = true;
    SchedulerBinding.instance.addPostFrameCallback(_measure);
  }

  /// Stops to watch [video].
  void remove(FeedVideoEntry video) {
    _videos.remove(video);
    if (identical(video.area._video, video)) video.area._video = null;
    if (identical(_chosen?.video, video)) _chosen = null;
    if (_videos.isNotEmpty) return;
    _app?.dispose();
    _app = null;
    _isHidden = false;
  }

  /// Makes [video] the one that plays: the user pressed it. The video that played stops.
  void choose(FeedVideoEntry video) {
    if (!_videos.contains(video)) return;
    _chosen = (video: video, floor: math.min(minPart, video._part));
    video.area._turn = _turn + 1;
    _select();
  }

  void _show(bool shows) {
    _isHidden = !shows;
    _select();
  }

  /// Runs after each frame that the app draws, and it asks for no frame. The scroll and the layout give the parts in view.
  void _measure(Duration _) {
    if (_videos.isEmpty) {
      _isWatching = false;
      return;
    }
    for (final video in _videos) {
      video._part = video.isActive ? partInView(video.box()) : 0;
    }
    _select();
    SchedulerBinding.instance.addPostFrameCallback(_measure);
  }

  FeedVideoEntry? _find(FeedArea area) {
    FeedVideoEntry? found;
    for (final video in _videos) {
      if (!identical(video.area, area)) continue;
      if (identical(video, _chosen?.video)) return video;
      final part = video._part;
      final best = found?._part ?? 0;
      // With two equal parts, the last one stays.
      if (part >= minPart && (part > best || part == best && identical(video, area._video))) found = video;
    }
    return found;
  }

  void _select() {
    if (_chosen case final chosen? when chosen.video._part < chosen.floor || !chosen.video.isActive) _chosen = null;
    _turn++;
    final totals = <FeedArea, double>{};
    for (final video in _videos) {
      totals[video.area] = (totals[video.area] ?? 0) + video._part;
    }
    FeedArea? first;
    for (final MapEntry(key: area, value: total) in totals.entries) {
      final video = _find(area);
      // The page can move below an open feed, for example after a turn of the phone. This does not stop the feed.
      if (video != null && !identical(video, area._video) && !area._isPage) area._turn = _turn;
      area._video = video;
      // Between two posts of a feed, no video is in view, but the feed is: the video below the feed does not start.
      if (video == null && total < minPart) continue;
      if (first == null || area._turn > first._turn || area._turn == first._turn && first._isPage) first = area;
    }
    final changes = <(FeedVideoEntry, FeedView)>[];
    for (final video in _videos) {
      final view = _isHidden || !identical(video.area._video, video)
          ? FeedView.none
          : identical(video.area, first)
          ? FeedView.plays
          : FeedView.shown;
      if (view == video._view) continue;
      video._view = view;
      changes.add((video, view));
    }
    // The video that played stops before the next one starts.
    changes.sort((a, b) => a.$2.index - b.$2.index);
    for (final (video, view) in changes) {
      if (_videos.contains(video) && video._view == view) video.onView(view);
    }
  }
}

/// The part of [box] on the screen, from 0 to 1. A box that is higher than the window is in view when it fills the window.
double partInView(RenderBox? box) {
  if (box == null || !box.attached || !box.hasSize || box.size.isEmpty) return 0;
  var full = Offset.zero & box.size;
  var seen = full;
  RenderObject child = box;
  while (true) {
    final parent = child.parent;
    if (parent == null || parent is RenderView) break;
    final transform = Matrix4.identity();
    parent.applyPaintTransform(child, transform);
    full = MatrixUtils.transformRect(transform, full);
    seen = MatrixUtils.transformRect(transform, seen);
    if (parent.describeApproximatePaintClip(child) case final clip?) seen = seen.intersect(clip);
    if (seen.width <= 0 || seen.height <= 0) return 0;
    child = parent;
  }
  final view = child.parent;
  if (view is! RenderView || full.isEmpty) return 0;
  final window = Offset.zero & view.size;
  seen = seen.intersect(window);
  if (seen.width <= 0 || seen.height <= 0) return 0;
  final part = math.max(seen.width * seen.height / (full.width * full.height), seen.height / window.height);
  // Two complete videos have the same part.
  return (part.clamp(0, 1) * 100).round() / 100;
}

/// The post of a feed: its area and its position.
class FeedPlace extends InheritedWidget {
  /// Gives the place to the post in [child].
  const FeedPlace({super.key, required this.feed, required this.index, required super.child});

  /// The feed.
  final FeedPosts feed;

  /// The position, from 0.
  final int index;

  /// The place of [context], or null out of a feed.
  static FeedPlace? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType();

  @override
  bool updateShouldNotify(FeedPlace oldWidget) => oldWidget.index != index || oldWidget.feed != feed;
}

/// A post for its feed.
abstract interface class FeedPost {
  /// Gives the focus to the picture, or to Try again after a failure.
  void takeFocus();
}

/// The posts of a feed that are there now.
class FeedPosts {
  /// The area of the feed.
  final FeedArea area = FeedArea();
  final Map<int, FeedPost> _posts = {};

  /// The post at [index], or null.
  FeedPost? operator [](int index) => _posts[index];

  /// Tells the position of [post].
  void put(int index, FeedPost post) {
    remove(post);
    _posts[index] = post;
  }

  /// The post goes away.
  void remove(FeedPost post) => _posts.removeWhere((_, other) => identical(other, post));
}

/// The option of the sound. It stays for the session, and each video starts with it.
final ValueNotifier<bool> feedSound = ValueNotifier(false);

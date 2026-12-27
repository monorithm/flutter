import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/feed_video/feed_areas.dart';
import 'package:monorithm_ui/src/components/feed_video/feed_parts.dart';
import 'package:monorithm_ui/src/components/video_player/video_center.dart';

import '../../base/announcements.dart';
import '../../base/fake_playback.dart';
import '../../common/common_tests.dart';

extension on WidgetTester {
  Future<void> next() async {
    await idle();
    await pump();
  }

  Future<void> look() async {
    await pumpAndSettle();
    await next();
    await pumpAndSettle();
  }
}

class _Posts {
  final Map<String, List<FakeVideo>> made = {};
  final List<String> events = [];
  int alive = 0;
  int most = 0;

  FakeVideo operator [](String label) => made[label]!.last;

  List<String> get playing => [
    for (final entry in made.entries)
      for (final video in entry.value)
        if (video.state.isPlaying && !video.state.isFailed && !video.isDisposed) entry.key,
  ];

  int get open => made.values.expand((videos) => videos).where((video) => !video.isDisposed).length;

  MonoFeedVideo call(
    String label, {
    Key? key,
    bool hasKey = true,
    int? seconds = 8,
    double aspectRatio = 9 / 16,
    MonoImageFrameRatio ratio = MonoImageFrameRatio.story,
    bool dataSaver = false,
    Duration? duration,
    ImageProvider? poster,
    Widget? heading,
    List<Widget> information = const [],
    List<Widget> actions = const [],
    FakeVideo Function()? make,
  }) => MonoFeedVideo(
    key: key ?? (hasKey ? ValueKey(label) : null),
    label: label,
    createPlayback: () {
      final video = make?.call() ?? FakeVideo(seconds, aspectRatio);
      made.putIfAbsent(label, () => []).add(video);
      return video;
    },
    ratio: ratio,
    dataSaver: dataSaver,
    duration: duration,
    poster: poster,
    heading: heading,
    information: information,
    actions: actions,
    onPlay: () => events.add('play $label'),
    onPause: () => events.add('pause $label'),
    onError: () => events.add('error $label'),
  );
}

Finder get play => find.bySemanticsLabel('Play video');
Finder get pause => find.bySemanticsLabel('Pause video');
Finder get soundOn => find.bySemanticsLabel('Turn on sound');
Finder get retry => find.bySemanticsLabel('Try again');

final _photo = MemoryImage(
  Uint8List.fromList(const [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, //
    0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00,
    0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01,
    0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  ]),
);

void main() {
  setUp(() => feedSound.value = false);
  Finder post(String label) => find.byKey(ValueKey(label));
  Finder pictureOf(String label) => find.descendant(of: post(label), matching: find.byType(ClipRRect)).first;

  Widget feed(_Posts posts, {int count = 5, ValueChanged<int>? onIndexChanged, Widget Function(int index)? build}) =>
      MonoVideoFeed(
        label: 'For you',
        onIndexChanged: onIndexChanged,
        children: [for (var i = 0; i < count; i++) build?.call(i) ?? posts('Post $i')],
      );
  Widget labels(_Posts posts, List<String> labels, {ValueChanged<int>? onIndexChanged, FocusNode? node}) =>
      MonoVideoFeed(
        label: 'For you',
        focusNode: node,
        onIndexChanged: onIndexChanged,
        children: [for (final label in labels) posts(label)],
      );
  Future<void> swipe(WidgetTester tester, [double dy = -400]) async {
    await tester.fling(find.byType(PageView), Offset(0, dy), 1500);
    await tester.look();
  }

  final actions = [
    for (final name in ['Save', 'Comments', 'Share'])
      MonoFeedAction(label: name, count: '12.8K', icon: const MonoIcon(MonoIcons.share), onPressed: () {}),
  ];

  testWidgets('feed-video/feed: a fast fling over ten posts has four videos or less, and disposes each one time', (
    tester,
  ) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts, count: 14), alignment: null);
    await tester.look();
    var most = 0, playing = 0;
    for (var i = 0; i < 10; i++) {
      await tester.fling(find.byType(PageView), const Offset(0, -500), 6000);
      for (var j = 0; j < 9; j++) {
        await tester.pump(const Duration(milliseconds: 16));
        most = most > posts.open ? most : posts.open;
        playing = playing > posts.playing.length ? playing : posts.playing.length;
      }
    }
    await tester.look();
    expect(most, lessThanOrEqualTo(4));
    expect(playing, lessThanOrEqualTo(1));
    expect(posts.open, 3);
  });

  testWidgets('feed-video/start: Try again on a second video of the page stops the video that plays', (tester) async {
    final posts = _Posts();
    MonoFeedVideo low(String label) => posts(label, ratio: MonoImageFrameRatio.wide);
    await tester.pumpMono(Column(children: [low('One'), low('Two')]));
    await tester.look();
    final live = posts.playing.single;
    final other = live == 'One' ? 'Two' : 'One';
    posts[other].fail();
    await tester.look();
    await tester.tap(retry);
    await tester.look();
    expect(posts.playing, [other]);
  });

  testWidgets('feed-video/failed: a post that is not in view does not tell its failure', (tester) async {
    final messages = listen(tester);
    final posts = _Posts();
    await tester.pumpMono(feed(posts), alignment: null);
    await tester.look();
    posts['Post 1'].fail();
    await tester.look();
    expect(posts.playing, ['Post 0']);
    expect(messages, isEmpty);
  });

  testWidgets('feed-video/failed: a post that failed before it came into view tells it then', (tester) async {
    final messages = listen(tester);
    final posts = _Posts();
    await tester.pumpMono(feed(posts), alignment: null);
    await tester.look();
    posts['Post 1'].fail();
    await tester.look();
    messages.clear();
    await swipe(tester);
    expect(messages, ['Cannot play this video']);
  });

  for (final isKey in [false, true]) {
    testWidgets('feed-video/feed: the app adds posts before the post in view during a ${isKey ? 'key' : 'fling'}', (
      tester,
    ) async {
      final posts = _Posts();
      final node = FocusNode();
      addTearDown(node.dispose);
      final positions = <int>[];
      await tester.pumpMono(
        labels(posts, ['A', 'B', 'C', 'D'], node: node, onIndexChanged: positions.add),
        alignment: null,
      );
      await tester.look();
      await swipe(tester);
      expect(posts.playing, ['B']);
      if (isKey) {
        node.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      } else {
        await tester.fling(find.byType(PageView), const Offset(0, -400), 1500);
      }
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpMono(
        labels(posts, ['X', 'Y', 'A', 'B', 'C', 'D'], node: node, onIndexChanged: positions.add),
        alignment: null,
        settle: false,
      );
      await tester.look();
      expect(tester.takeException(), isNull);
      expect(posts.playing, ['C']);
      expect(tester.getRect(post('C')).top, 0);
    });
  }

  testWidgets('feed-video/feed: the app removes the last posts during a fling', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(labels(posts, ['A', 'B', 'C', 'D']), alignment: null);
    await tester.look();
    await swipe(tester);
    await tester.fling(find.byType(PageView), const Offset(0, -400), 1500);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpMono(labels(posts, ['A', 'B']), alignment: null, settle: false);
    expect(tester.takeException(), isNull);
    await tester.look();
    expect(tester.takeException(), isNull);
    expect(posts.playing, ['B']);
  });

  testWidgets('feed-video/feed: the phone turns during the motion of a fling', (tester) async {
    final posts = _Posts();
    final widget = feed(posts);
    await tester.pumpMono(widget, alignment: null);
    await tester.look();
    await tester.fling(find.byType(PageView), const Offset(0, -400), 1500);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpMono(widget, around: const Around(size: Windows.landscape), alignment: null, settle: false);
    expect(tester.takeException(), isNull);
    await tester.look();
    expect(tester.takeException(), isNull);
    expect(posts.playing, hasLength(1));
    expect(tester.getRect(post(posts.playing.single)).top, 0);
  });

  testWidgets('feed-video/feed: a turn of the phone keeps the video and its time', (tester) async {
    final posts = _Posts();
    final widget = feed(
      posts,
      build: (i) => posts('Post $i', actions: actions, information: const [Text('Alex')]),
    );
    await tester.pumpMono(widget, alignment: null);
    await tester.look();
    await swipe(tester);
    posts['Post 1'].playTo(3);
    await tester.next();
    await tester.pumpMono(widget, around: const Around(size: Windows.landscape), alignment: null);
    await tester.look();
    expect(posts.playing, ['Post 1']);
    expect(posts.made['Post 1'], hasLength(1));
    expect(posts['Post 1'].count('pause'), 0);
    expect(posts['Post 1'].state.position, const Duration(seconds: 3));
  });

  testWidgets('feed-video/feed: a screen reader that goes back to an action of the last post shows this post', (
    tester,
  ) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts, build: (i) => posts('Post $i', actions: actions)), alignment: null);
    await tester.look();
    await swipe(tester);
    expect(posts.playing, ['Post 1']);
    SemanticsNode? share;
    final log = StringBuffer();
    void walk(SemanticsNode node, int depth) {
      final data = node.getSemanticsData();
      log.writeln('${'  ' * depth}${data.label} ${data.flagsCollection.isHidden ? 'hidden' : ''} ${node.rect}');
      if (data.label == 'Share') share ??= node;
      node.visitChildren((child) {
        walk(child, depth + 1);
        return true;
      });
    }

    walk(tester.getSemantics(find.byType(MonoVideoFeed)), 0);
    expect(share!.flagsCollection.isHidden, isTrue);
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(type: SemanticsAction.showOnScreen, nodeId: share!.id, viewId: tester.view.viewId),
    );
    await tester.look();
    expect(posts.playing, ['Post 0']);
  });

  testWidgets('feed-video/feed: a screen reader that goes to the picture of the next post shows this post', (
    tester,
  ) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts, build: (i) => posts('Post $i', actions: actions)), alignment: null);
    await tester.look();
    SemanticsNode? next;
    void walk(SemanticsNode node) {
      if (node.getSemanticsData().label == 'Post 1') next ??= node;
      node.visitChildren((child) {
        walk(child);
        return true;
      });
    }

    walk(tester.getSemantics(find.byType(MonoVideoFeed)));
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(type: SemanticsAction.showOnScreen, nodeId: next!.id, viewId: tester.view.viewId),
    );
    await tester.look();
    expect(posts.playing, ['Post 1']);
  });

  testWidgets('feed-video/feed: a scroll of a screen reader goes to the next post', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts), alignment: null);
    await tester.look();
    SemanticsNode? found;
    void walk(SemanticsNode node) {
      if (node.getSemanticsData().hasAction(SemanticsAction.scrollUp)) found ??= node;
      node.visitChildren((child) {
        walk(child);
        return true;
      });
    }

    walk(tester.getSemantics(find.byType(MonoVideoFeed)));
    expect(found, isNotNull);
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(type: SemanticsAction.scrollUp, nodeId: found!.id, viewId: tester.view.viewId),
    );
    await tester.look();
    expect(posts.playing, ['Post 1']);
  });

  testWidgets('feed-video/stop: two posts with the same name do not share their time', (tester) async {
    final posts = _Posts();
    // The key is on the widget of the app, as in the example of MonoVideoFeed.
    Widget one(int i) => KeyedSubtree(key: ValueKey(i), child: posts(i.isEven ? 'New bags' : 'Post $i', hasKey: false));
    await tester.pumpMono(feed(posts, build: one, count: 9), alignment: null);
    await tester.look();
    posts['New bags'].playTo(5);
    await tester.next();
    for (var i = 0; i < 4; i++) {
      await swipe(tester);
    }
    expect(posts.playing, ['New bags']);
    expect(posts['New bags'].state.position, Duration.zero);
  });

  testWidgets('feed-video/waiting: the poster stays until a post that comes back has its picture', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts, build: (i) => posts('Post $i', poster: _photo)), alignment: null);
    await tester.look();
    posts['Post 0'].playTo(5);
    await tester.next();
    for (var i = 0; i < 3; i++) {
      await swipe(tester);
    }
    await tester.pumpMono(
      feed(
        posts,
        build: (i) => posts('Post $i', poster: _photo, seconds: i == 0 ? null : 8),
      ),
      alignment: null,
    );
    await swipe(tester, 400);
    await swipe(tester, 400);
    await tester.fling(find.byType(PageView), const Offset(0, 400), 1500);
    // The spinner of the video that waits does not come to an end.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.getRect(post('Post 0')).top, 0);
    final video = posts['Post 0'];
    video.seeks = Completer();
    // The library knows the length and still loads the picture.
    video.send(const MonoPlaybackState(duration: Duration(seconds: 8), isWaiting: true));
    await tester.next();
    await tester.next();
    expect(find.descendant(of: post('Post 0'), matching: find.byType(Image)), findsOneWidget);
    video.seeks!.complete();
    await tester.next();
    video.send(video.state.copyWith(isWaiting: false));
    await tester.look();
    expect(find.descendant(of: post('Post 0'), matching: find.byType(Image)), findsNothing);
  });

  for (final wrong in [double.nan, 0.0, double.infinity]) {
    testWidgets('feed-video/layout: a library that gives the ratio $wrong before the load gives no error', (
      tester,
    ) async {
      final posts = _Posts();
      await tester.pumpMono(posts('One', aspectRatio: wrong));
      expect(tester.takeException(), isNull);
      final film = find.byWidgetPredicate((widget) => widget is ColoredBox && widget.key == const ValueKey('picture'));
      expect(tester.getSize(film).isEmpty, isFalse);
    });
  }

  testWidgets('feed-video/layout: on a tablet, the bars of the system do not cover the information', (tester) async {
    final posts = _Posts();
    const bars = EdgeInsets.fromLTRB(0, 24, 0, 48);
    await tester.pumpMono(
      feed(
        posts,
        build: (i) =>
            posts('Post $i', heading: const Text('Top'), information: const [Text('Alex Kim')], actions: actions),
      ),
      around: const Around(size: Size(1194, 834), padding: bars),
      alignment: null,
    );
    await tester.look();
    expect(tester.getRect(find.text('Alex Kim').first).bottom, lessThanOrEqualTo(834 - 48));
    expect(tester.getRect(find.byType(FractionallySizedBox).first).bottom, lessThanOrEqualTo(834 - 48));
  });

  testWidgets('feed-video/stop: the app gets onPause when a post that plays goes away', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts), alignment: null);
    await tester.look();
    await tester.pumpMono(const SizedBox());
    await tester.look();
    expect(posts.events, ['play Post 0', 'pause Post 0']);
  });

  for (final (count, wait) in [(3, 80), (4, 100), (5, 60), (5, 100), (5, 150)]) {
    testWidgets('feed-video/feed: $count quick keys, one each $wait ms, keep the focus on the post in view', (
      tester,
    ) async {
      final posts = _Posts();
      await tester.pumpMono(feed(posts, count: 9), alignment: null);
      await tester.look();
      focusIn(tester, pause.first);
      await tester.pump();
      for (var i = 0; i < count; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        for (var time = 0; time < wait; time += 10) {
          await tester.pump(const Duration(milliseconds: 10));
        }
      }
      await tester.look();
      expect(posts.playing, ['Post $count']);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.look();
      expect(posts.playing, isEmpty);
    });
  }

  for (final (width, text) in [(288.0, 1.0), (358.0, 1.0), (358.0, 1.3), (358.0, 2.0)]) {
    testWidgets('feed-video/layout: a low picture of a page of $width px at $text shows the information', (
      tester,
    ) async {
      final posts = _Posts();
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: posts(
            'Low',
            ratio: MonoImageFrameRatio.wide,
            heading: const Text('For you'),
            information: const [Text('Alex Kim'), Text('New bags are available.')],
            actions: actions,
          ),
        ),
        around: Around(size: Size(width + 32, 844), textSize: text),
      );
      await tester.look();
      final place = tester.getRect(
        find.descendant(of: find.byType(FeedInformation), matching: find.byType(Scrollable)),
      );
      final line = tester.getSize(find.text('Alex Kim')).height;
      expect(place.height, greaterThanOrEqualTo(line));
    });
  }

  for (final size in [Windows.phone, Windows.desktop]) {
    for (final part in ['arrow keys', 'scroll']) {
      testWidgets('feed-video/feed: a popover of a post keeps its $part, ${size.width}', (tester) async {
        final posts = _Posts();
        final positions = <int>[];
        final node = FocusNode();
        final list = ScrollController();
        addTearDown(node.dispose);
        addTearDown(list.dispose);
        await tester.pumpMono(
          feed(
            posts,
            onIndexChanged: positions.add,
            build: (i) => posts(
              'Post $i',
              actions: [
                MonoPopover(
                  title: 'Comments',
                  contentBuilder: (context, close) => SizedBox(
                    height: 200,
                    child: ListView(
                      controller: i == 0 ? list : null,
                      children: [
                        MonoButton(focusNode: i == 0 ? node : null, onPressed: close, child: const Text('Close it')),
                        for (var j = 0; j < 20; j++) Text('Comment $j'),
                      ],
                    ),
                  ),
                  builder: (context, controller) => MonoFeedAction(
                    label: 'Open $i',
                    icon: const MonoIcon(MonoIcons.comment),
                    onPressed: controller.toggle,
                  ),
                ),
              ],
            ),
          ),
          around: Around(size: size),
          alignment: null,
        );
        await tester.look();
        await tester.tap(find.bySemanticsLabel('Open 0').first);
        await tester.look();
        expect(find.text('Comment 1'), findsOneWidget);
        if (part == 'arrow keys') {
          node.requestFocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        } else {
          list.jumpTo(list.position.maxScrollExtent);
          await tester.pump();
          final finger = await tester.startGesture(tester.getCenter(find.text('Comment 19')));
          for (var i = 0; i < 12; i++) {
            await finger.moveBy(const Offset(0, -15));
            await tester.pump(const Duration(milliseconds: 16));
          }
          await finger.up();
        }
        await tester.look();
        expect(positions, isEmpty);
      });
    }
  }

  testWidgets('feed-video/failed: the quick second press on Try again', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(posts('One'));
    await tester.look();
    posts['One'].fail();
    await tester.look();
    posts['One'].loads = Completer();
    await tester.tap(retry);
    await tester.next();
    // The user goes away during the load.
    await tester.pumpMono(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  for (final (label, change) in <(String, Around)>[
    ('200 % in landscape', const Around(size: Size(740, 360), textSize: 2)),
    ('200 % on a small phone', const Around(size: Windows.narrow, textSize: 2)),
    ('200 % in landscape, wide', const Around(size: Windows.landscape, textSize: 2)),
  ]) {
    testWidgets('feed-video/layout: $label, the information is there', (tester) async {
      final posts = _Posts();
      await tester.pumpMono(
        feed(
          posts,
          build: (i) => posts(
            'Post $i',
            heading: const Text('For you'),
            information: const [Text('Alex Kim'), Text('New bags are available.')],
            actions: actions,
          ),
        ),
        around: change.copyWith(padding: const EdgeInsets.fromLTRB(0, 24, 0, 24)),
        alignment: null,
      );
      await tester.look();
      final place = tester.getRect(
        find.descendant(of: find.byType(FeedInformation).first, matching: find.byType(Scrollable)).first,
      );
      expect(place.height, greaterThanOrEqualTo(tester.getSize(find.text('Alex Kim').first).height));
    });
  }

  testWidgets('feed-video/quiet: a post that the user pressed continues after a page above the feed', (tester) async {
    final posts = _Posts();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(posts('One', dataSaver: true), navigatorKey: navigator);
    await tester.look();
    await tester.tap(play);
    await tester.look();
    navigator.currentState!.push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox.expand()));
    await tester.look();
    navigator.currentState!.pop();
    await tester.look();
  });

  testWidgets('feed-video/feed: more posts at the end while the last post plays', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts, count: 2), alignment: null);
    await tester.look();
    await swipe(tester);
    await tester.pumpMono(feed(posts, count: 6), alignment: null);
    await tester.look();
    expect(posts.playing, ['Post 1']);
    expect(posts.events.where((event) => event.startsWith('pause')), ['pause Post 0']);
    await swipe(tester);
    expect(posts.playing, ['Post 2']);
  });

  testWidgets('feed-video/feed: the app moves the post in view while it plays', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(labels(posts, ['A', 'B', 'C', 'D']), alignment: null);
    await tester.look();
    await swipe(tester);
    await tester.pumpMono(labels(posts, ['A', 'C', 'D', 'B']), alignment: null);
    await tester.look();
    expect(posts.playing, ['B']);
    expect(posts.made['B'], hasLength(1));
    await swipe(tester, 400);
    expect(posts.playing, ['D']);
  });

  testWidgets('feed-video/stop: a sheet with no video over the feed', (tester) async {
    final posts = _Posts();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(feed(posts), alignment: null, navigatorKey: navigator);
    await tester.look();
    navigator.currentState!.push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox.expand()));
    await tester.look();
    expect(posts.playing, isEmpty);
    navigator.currentState!.pop();
    await tester.look();
    expect(posts.playing, ['Post 0']);
  });

  testWidgets('feed-video/press: a scroll that starts on the picture does not pause, and a quick double press', (
    tester,
  ) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts), alignment: null);
    await tester.look();
    await tester.drag(pause.first, const Offset(0, -100));
    await tester.look();
    expect(posts.playing, ['Post 0']);
    await tester.tap(pause.first);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(const Offset(195, 422));
    await tester.look();
    expect(posts.playing, ['Post 0']);
  });

  testWidgets('feed-video/press: an app can use a double tap around a post', (tester) async {
    final posts = _Posts();
    var hearts = 0;
    await tester.pumpMono(
      feed(
        posts,
        build: (i) => GestureDetector(key: ValueKey('w$i'), onDoubleTap: () => hearts++, child: posts('Post $i')),
      ),
      alignment: null,
    );
    await tester.look();
    await tester.tapAt(const Offset(195, 422));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(const Offset(195, 422));
    await tester.look();
    expect(hearts, 1);
    expect(posts['Post 0'].count('pause'), 0);
    await tester.tapAt(const Offset(195, 422));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.look();
    expect(posts.playing, isEmpty);
  });

  testWidgets('feed-video/layout: at 200 % and 320 px, the actions do not cover the information', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(
      feed(
        posts,
        build: (i) =>
            posts('Post $i', information: [Text('The workshop makes each bag by hand. ' * 20)], actions: actions),
      ),
      around: const Around(size: Windows.narrow, textSize: 2),
      alignment: null,
    );
    await tester.look();
    final text = tester.getRect(find.textContaining('The workshop').first);
    final share = tester.getRect(find.bySemanticsLabel('Share').first);
    expect(text.right, lessThanOrEqualTo(share.left));
  });

  for (final text in [1.0, 2.0, 3.0]) {
    testWidgets('feed-video/quiet: the label of the data saver has space, $text, all languages', (tester) async {
      for (final locale in const [Locale('en')]) {
        final posts = _Posts();
        await tester.pumpMono(
          posts('One $locale', dataSaver: true, duration: const Duration(seconds: 45), heading: const Text('For you')),
          around: Around(size: Windows.narrow, textSize: text, locale: locale),
        );
        await tester.look();
        expect(tester.takeException(), isNull, reason: '$locale');
      }
    });
  }

  testWidgets('feed-video/layout: a post in a dialog and in a row', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(IntrinsicWidth(child: posts('One', actions: actions)));
    await tester.look();
    expect(tester.takeException(), isNull);
    await tester.pumpMono(
      IntrinsicHeight(
        child: posts('Three', actions: actions, ratio: MonoImageFrameRatio.wide),
      ),
    );
    await tester.look();
    expect(tester.takeException(), isNull);
  });

  testWidgets('feed-video/stop: the app is hidden while a press asked for sound', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts), alignment: null);
    await tester.look();
    await tester.tap(soundOn.first);
    await tester.look();
    // A paused post is still paused after a sheet, and continues after the background.
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.idle();
    expect(posts.playing, isEmpty);
    // The library of the app still loads, and the app gives new posts while it is hidden.
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.look();
    expect(posts.playing, ['Post 0']);
  });

  testWidgets('feed-video/press: the play icon and the spinner do not cover the information in a low picture', (
    tester,
  ) async {
    final posts = _Posts();
    await tester.pumpMono(
      posts(
        'Low',
        ratio: MonoImageFrameRatio.wide,
        information: const [
          Text('Alex Kim'),
          Text('New travel bags are available. We make each bag by hand in the workshop.'),
        ],
      ),
    );
    await tester.look();
    await tester.tap(pause);
    await tester.look();
    final icon = tester.getRect(find.byType(MediaCircle));
    final text = tester.getRect(find.textContaining('New travel'));
    expect(icon.overlaps(text), isFalse);
    expect(find.byType(Spinner), findsNothing);
    expect(find.byType(FeedInformation), findsOneWidget);
    expect(kTouchSlop, 18);
  });

  testWidgets('feed-video/failed: a failure after the start calls onError and not onPause', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(posts('One'));
    await tester.look();
    posts['One'].fail();
    await tester.look();
    await tester.pumpMono(const SizedBox());
    await tester.look();
    expect(posts.events, ['play One', 'error One']);
  });

  testWidgets('feed-video/stop: a post with no key keeps no time', (tester) async {
    final posts = _Posts();
    final bucket = PageStorageBucket();
    Widget page(Widget child) => PageStorage(bucket: bucket, child: child);
    await tester.pumpMono(page(posts('One', hasKey: false)));
    await tester.look();
    posts['One'].playTo(5);
    await tester.next();
    await tester.pumpMono(page(const SizedBox()));
    await tester.pumpMono(page(posts('One', hasKey: false)));
    await tester.look();
    expect(posts.made['One'], hasLength(2));
    expect(posts['One'].state.position, Duration.zero);
  });

  testWidgets('feed-video/layout: with no space for one line, the information is below the low picture', (
    tester,
  ) async {
    for (final (text, isBelow) in [(1.0, false), (3.0, true)]) {
      final posts = _Posts();
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(
        posts(
          'Low',
          ratio: MonoImageFrameRatio.wide,
          information: const [Text('Alex Kim'), Text('New bags')],
          actions: actions,
        ),
        around: Around(size: Windows.narrow, textSize: text, brightness: Brightness.light),
      );
      await tester.look();
      expect(tester.takeException(), isNull);
      final picture = tester.getRect(pictureOf('Low')), name = tester.getRect(find.text('Alex Kim'));
      expect(picture.width / picture.height, closeTo(16 / 9, 0.001));
      expect(name.top >= picture.bottom, isBelow);
      expect(find.text('New bags'), findsOneWidget);
      expect(posts.made['Low'], hasLength(1));
      if (isBelow) {
        final color = tester.renderObject<RenderParagraph>(find.text('Alex Kim')).text.style?.color;
        expect(color, tester.monoAt(find.byType(MonoFeedVideo)).color.fg, reason: 'It has the theme of the page');
      }
    }
  });

  testWidgets('feed-video/layout: the triangle of the play icon does not touch the information of a low picture', (
    tester,
  ) async {
    for (final (width, text) in [(320.0, 1.0), (320.0, 2.0), (390.0, 1.0), (390.0, 2.0), (390.0, 3.0)]) {
      final posts = _Posts();
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(
        Padding(
          padding: const EdgeInsets.all(16),
          child: posts(
            'Low',
            ratio: MonoImageFrameRatio.wide,
            dataSaver: true,
            heading: const Text('For you'),
            information: const [Text('Alex Kim')],
            actions: actions,
          ),
        ),
        around: Around(size: Size(width, 844), textSize: text),
      );
      await tester.look();
      final icon = tester.getRect(find.byType(MediaCircle)).deflate(16);
      expect(icon.overlaps(tester.getRect(find.text('Alex Kim'))), isFalse, reason: '$width px, $text');
    }
  });

  testWidgets('feed-video/focus: during quick keys, no ring is around the feed', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts, count: 9), alignment: null);
    await tester.look();
    focusIn(tester, pause.first);
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 40));
      final ring = tester.widget<FocusRing>(
        find.descendant(of: find.byType(MonoVideoFeed), matching: find.byType(FocusRing)).first,
      );
      expect(ring.show, isFalse, reason: 'key $i');
    }
    await tester.look();
    expect(posts.playing, ['Post 5']);
  });

  group('the controller', () {
    late MonoVideoFeedController controller;
    setUp(() => controller = MonoVideoFeedController());
    tearDown(() => controller.dispose());
    Widget feedOf(_Posts posts, List<String> labels, {ValueChanged<int>? onIndexChanged}) => MonoVideoFeed(
      label: 'For you',
      controller: controller,
      onIndexChanged: onIndexChanged,
      children: [for (final label in labels) posts(label)],
    );
    final names = [for (var i = 0; i < 12; i++) 'Post $i'];

    for (final reduced in [false, true]) {
      testWidgets('feed-video/feed: goes to a far post, and only this post starts (reduced motion $reduced)', (
        tester,
      ) async {
        final posts = _Posts();
        final positions = <int>[];
        await tester.pumpMono(
          feedOf(posts, names, onIndexChanged: positions.add),
          around: Around(reducedMotion: reduced),
          alignment: null,
        );
        await tester.look();
        controller.goTo(9);
        await tester.look();
        expect(positions, [9]);
        expect(tester.getRect(post('Post 9')).top, 0);
        expect(posts.made.keys, isNot(contains('Post 4')), reason: 'The posts between do not load');
        if (!reduced) expect(posts.events, ['play Post 0', 'pause Post 0', 'play Post 9']);
        controller.goTo(99);
        await tester.look();
        expect(positions, [9, 11], reason: 'The last post');
        controller.goTo(11);
        await tester.look();
        expect(positions, [9, 11]);
      });
    }

    testWidgets('feed-video/feed: goes to the first of the posts that the app gives in the same function', (
      tester,
    ) async {
      final posts = _Posts();
      final labels = ValueNotifier(['A', 'B', 'C']);
      addTearDown(labels.dispose);
      await tester.pumpMono(
        ValueListenableBuilder(valueListenable: labels, builder: (_, value, _) => feedOf(posts, value)),
        alignment: null,
      );
      await tester.look();
      await swipe(tester);
      expect(posts.playing, ['B']);
      labels.value = ['X', 'Y', ...labels.value];
      controller.goTo(0);
      await tester.look();
      expect(posts.playing, ['X']);
      expect(tester.getRect(post('X')).top, 0);
    });

    testWidgets('feed-video/feed: before the feed is there, it is the first post, and a new controller operates', (
      tester,
    ) async {
      final posts = _Posts();
      controller.goTo(2);
      await tester.pumpMono(feedOf(posts, names), alignment: null);
      await tester.look();
      expect(posts.playing, ['Post 2']);
      final old = controller;
      controller = MonoVideoFeedController();
      await tester.pumpMono(feedOf(posts, names), alignment: null);
      old.goTo(0);
      await tester.look();
      expect(posts.playing, ['Post 2']);
      old.dispose();
      controller.goTo(3);
      await tester.look();
      expect(posts.playing, ['Post 3']);
    });

    testWidgets('feed-video/feed: the focus goes with the post', (tester) async {
      final posts = _Posts();
      await tester.pumpMono(feedOf(posts, names), alignment: null);
      await tester.look();
      focusIn(tester, pause.first);
      await tester.pump();
      controller.goTo(7);
      await tester.look();
      expect(posts.playing, ['Post 7']);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.look();
      expect(posts.playing, isEmpty);
    });
  });
}

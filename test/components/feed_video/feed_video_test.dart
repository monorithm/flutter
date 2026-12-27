import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/press_scale.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/feed_video/feed_areas.dart';
import 'package:monorithm_ui/src/components/feed_video/feed_parts.dart';
import 'package:monorithm_ui/src/components/video_player/video_center.dart';

import '../../base/announcements.dart';
import '../../base/fake_playback.dart';
import '../../common/common_tests.dart';

extension on WidgetTester {
  /// The video told its state, and the next frame shows it.
  Future<void> next() async {
    await idle();
    await pump();
  }

  /// The posts look at their place after a frame, thus a start needs a second frame.
  Future<void> look() async {
    await pumpAndSettle();
    await next();
    await pumpAndSettle();
  }
}

/// The videos that the posts made, and what the app got.
class _Posts {
  final Map<String, List<FakeVideo>> made = {};
  final List<String> events = [];

  FakeVideo operator [](String label) => made[label]!.last;

  bool isPlaying(String label) => switch (made[label]?.last.state) {
    final state? => state.isPlaying && !state.isFailed,
    null => false,
  };

  List<String> get playing => [
    for (final label in made.keys)
      if (isPlaying(label)) label,
  ];

  MonoFeedVideo call(
    String label, {
    Key? key,
    int? seconds = 8,
    double aspectRatio = 9 / 16,
    MonoImageFrameRatio ratio = MonoImageFrameRatio.story,
    bool dataSaver = false,
    Duration? duration,
    ImageProvider? poster,
    Widget? heading,
    List<Widget> information = const [],
    List<Widget> actions = const [],
  }) => MonoFeedVideo(
    key: key ?? ValueKey(label),
    label: label,
    createPlayback: () {
      final video = FakeVideo(seconds, aspectRatio);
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

Finder byGlyph(MonoIconData icon) => find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == icon);
Finder get play => find.bySemanticsLabel('Play video');
Finder get pause => find.bySemanticsLabel('Pause video');
Finder get soundOn => find.bySemanticsLabel('Turn on sound');
Finder get soundOff => find.bySemanticsLabel('Turn off sound');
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
  const wide = Around(size: Windows.desktop, density: MonoDensity.pointer);
  final icon = find.byType(MediaCircle);
  final film = find.byWidgetPredicate((widget) => widget is ColoredBox && widget.key == const ValueKey('picture'));
  setUp(() => feedSound.value = false);

  Finder post(String label) => find.byKey(ValueKey(label));
  Finder pictureOf(String label) => find.descendant(of: post(label), matching: find.byType(ClipRRect)).first;
  bool hasFocus(WidgetTester tester, Finder finder) =>
      tester.semanticsOf(finder).flagsCollection.isFocused.toBoolOrNull() ?? false;

  /// A list with [space] px before the post, in which the user scrolls.
  Widget list(ScrollController scroll, List<Widget> posts, {double space = 0}) => ListView(
    controller: scroll,
    children: [
      SizedBox(height: space),
      ...posts,
      const SizedBox(height: 2000),
    ],
  );

  Widget feed(_Posts posts, {int count = 5, ValueChanged<int>? onIndexChanged, Widget Function(int index)? build}) =>
      MonoVideoFeed(
        label: 'For you',
        onIndexChanged: onIndexChanged,
        children: [for (var i = 0; i < count; i++) build?.call(i) ?? posts('Post $i')],
      );

  Future<void> swipe(WidgetTester tester) async {
    await tester.fling(find.byType(PageView), const Offset(0, -400), 1500);
    await tester.look();
  }

  testWidgets('feed-video/role: names for the feed, each post, the picture, the sound, and the actions', (
    tester,
  ) async {
    final posts = _Posts();
    await tester.pumpMono(
      feed(
        posts,
        build: (i) => posts(
          'Post $i',
          actions: [MonoFeedAction(label: 'Share', icon: const MonoIcon(MonoIcons.share), onPressed: () {})],
        ),
      ),
      alignment: null,
    );
    await tester.look();
    expect(tester.getSemantics(find.byType(MonoVideoFeed)), isSemantics(label: 'For you', isFocusable: true));
    // A screen reader stops at no node without a name.
    void visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      if (data.flagsCollection.isFocused != ui.Tristate.none) expect(data.label, isNotEmpty);
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester.getSemantics(find.byType(MonoVideoFeed)));
    expect(tester.semanticsOf(post('Post 0')).label, 'Post 0');
    expect(tester.semanticsOf(pause.first), isSemantics(label: 'Pause video', isButton: true, hasTapAction: true));
    expect(soundOn, findsWidgets);
    expect(tester.semanticsOf(find.bySemanticsLabel('Share').first), isSemantics(isButton: true));
    expect(find.bySemanticsLabel('Actions'), findsWidgets);
  });

  testWidgets('feed-video/start: the video starts at 60 % in view, without sound', (tester) async {
    final posts = _Posts();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    // The picture is 693 px high in a window of 844 px.
    await tester.pumpMono(list(scroll, [posts('One')], space: 844), alignment: null);
    scroll.jumpTo(693 * 0.5);
    await tester.look();
    expect(posts.playing, isEmpty);
    scroll.jumpTo(693 * 0.65);
    await tester.look();
    expect(posts.playing, ['One']);
    expect(posts.events, ['play One']);
    expect(posts['One'].calls.first, 'muted true');
    expect(icon, findsNothing);
  });

  testWidgets('feed-video/start: only the video with the largest part in view plays', (tester) async {
    final posts = _Posts();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    MonoFeedVideo wide(String label) => posts(label, ratio: MonoImageFrameRatio.wide);
    await tester.pumpMono(list(scroll, [wide('One'), wide('Two'), wide('Three')]), alignment: null);
    await tester.look();
    expect(posts.playing, hasLength(1));
    scroll.jumpTo(219.0 + 40);
    await tester.look();
    expect(posts.playing, hasLength(1));
    expect(posts.playing, isNot(['One']));
  });

  testWidgets('feed-video/start: a feed over the page plays, and the page below does not start between two posts', (
    tester,
  ) async {
    final posts = _Posts();
    await tester.pumpMono(
      Navigator(
        onGenerateRoute: (settings) => PageRouteBuilder<void>(
          pageBuilder: (context, _, _) => Center(child: SizedBox(width: 300, child: posts('Page'))),
        ),
      ),
      alignment: null,
    );
    await tester.look();
    expect(posts.playing, ['Page']);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    // Not opaque: the page stays on the screen below it.
    navigator.push(PageRouteBuilder<void>(opaque: false, pageBuilder: (_, _, _) => feed(posts)));
    await tester.look();
    expect(posts.playing, ['Post 0']);
    final plays = posts['Page'].count('play');
    final finger = await tester.startGesture(tester.getCenter(find.byType(PageView)));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, -60));
      await tester.next();
      expect(posts.playing.length, lessThanOrEqualTo(1));
    }
    await finger.up();
    await tester.look();
    expect(posts.playing, ['Post 1']);
    expect(posts['Page'].count('play'), plays);
    navigator.pop();
    await tester.look();
    expect(posts.playing, ['Page']);
  });

  testWidgets('feed-video/stop: out of view, below a page, and in a hidden app, and it continues from the same time', (
    tester,
  ) async {
    final posts = _Posts();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(
      Navigator(
        onGenerateRoute: (settings) =>
            PageRouteBuilder<void>(pageBuilder: (context, _, _) => list(scroll, [posts('One')])),
      ),
      alignment: null,
    );
    await tester.look();
    posts['One'].playTo(3);
    await tester.next();
    // The user paused it. It then starts again when it comes back.
    await tester.tap(pause);
    await tester.look();
    expect(posts.playing, isEmpty);
    expect(icon, findsOneWidget);
    scroll.jumpTo(600);
    await tester.look();
    expect(icon, findsNothing);
    scroll.jumpTo(0);
    await tester.look();
    expect(posts.playing, ['One']);
    expect(posts['One'].state.position, const Duration(seconds: 3));

    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    navigator.push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox.expand()));
    await tester.look();
    expect(posts.playing, isEmpty);
    navigator.pop();
    await tester.look();
    expect(posts.playing, ['One']);

    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.idle();
    expect(posts.playing, isEmpty);
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.look();
    expect(posts.playing, ['One']);
    expect(posts.made['One'], hasLength(1));
  });

  testWidgets('feed-video/stop: a hidden destination of an app does not play', (tester) async {
    final posts = _Posts();
    Future<void> show(int index) async {
      await tester.pumpMono(IndexedStack(index: index, children: [posts('One'), const SizedBox.expand()]));
      await tester.look();
    }

    await show(0);
    expect(posts.playing, ['One']);
    await show(1);
    expect(posts.playing, isEmpty);
    await show(0);
    expect(posts.playing, ['One']);
  });

  testWidgets('feed-video/stop: a post that the feed removed comes back at the same time', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts), alignment: null);
    await tester.look();
    posts['Post 0'].playTo(5);
    await tester.next();
    await swipe(tester);
    await swipe(tester);
    await swipe(tester);
    expect(posts.made['Post 0']!.single.isDisposed, isTrue);
    for (var i = 0; i < 3; i++) {
      await tester.fling(find.byType(PageView), const Offset(0, 400), 1500);
      await tester.look();
    }
    expect(posts.made['Post 0'], hasLength(2));
    expect(posts['Post 0'].state.position, const Duration(seconds: 5));
    expect(posts.playing, ['Post 0']);
  });

  testWidgets('feed-video/no-sound: no video starts with sound before the user turned it on', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts), alignment: null);
    await tester.look();
    await swipe(tester);
    for (final videos in posts.made.values) {
      expect(videos.single.calls.where((call) => call == 'muted false'), isEmpty);
      expect(videos.single.calls.first, 'muted true');
    }
  });

  testWidgets('feed-video/quiet: with a large text, the label of the data saver is below the heading', (tester) async {
    for (final textSize in [1.0, 2.0, 3.0]) {
      final posts = _Posts();
      await tester.pumpMono(
        SizedBox(width: 260, child: posts('Post', dataSaver: true, heading: const Text('For you'))),
        around: Around(size: Windows.narrow, textSize: textSize),
      );
      final heading = tester.getRect(find.text('For you'));
      final saver = tester.getRect(find.text('Data saver'));
      expect(heading.overlaps(saver), isFalse, reason: '$textSize');
      expect(saver.top > heading.bottom, textSize > 1, reason: '$textSize');
      expect(heading.height, lessThan(24 * textSize * 1.2), reason: 'One line at $textSize');
    }
  });

  testWidgets('feed-video/quiet: with reduced motion or the data saver, nothing loads before the press', (
    tester,
  ) async {
    for (final saver in [true, false]) {
      final posts = _Posts();
      await tester.pumpMono(
        posts('Quiet $saver', dataSaver: saver, duration: const Duration(seconds: 45), poster: _photo),
        around: Around(reducedMotion: !saver),
      );
      await tester.look();
      expect(posts.made, isEmpty);
      expect(icon, findsOneWidget);
      expect(find.text('0:45'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Data saver'), saver ? findsOneWidget : findsNothing);
      expect(tester.semanticsOf(play).hint, '0:45');
      await tester.tap(play);
      await tester.next();
      expect(posts['Quiet $saver'].count('play'), 1);
      expect(posts.events, ['play Quiet $saver']);
      expect(find.text('0:45'), findsNothing);
    }
  });

  testWidgets('feed-video/quiet: a press plays this video only, and the next post waits', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts, build: (i) => posts('Post $i', dataSaver: true)), alignment: null);
    await tester.look();
    await tester.tap(play.first);
    await tester.look();
    expect(posts.playing, ['Post 0']);
    await swipe(tester);
    expect(posts.playing, isEmpty);
    expect(posts.made.keys, ['Post 0']);
  });

  testWidgets('feed-video/quiet: a press before the data is there plays the video one time', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(posts('One', dataSaver: true, seconds: null));
    await tester.look();
    await tester.tap(play);
    await tester.next();
    expect(find.byType(Spinner), findsOneWidget);
    posts['One'].send(posts['One'].state.copyWith(isWaiting: false, duration: const Duration(seconds: 9)));
    await tester.next();
    expect(find.byType(Spinner), findsNothing);
    expect(posts['One'].count('play'), 1);
    expect(posts.playing, ['One']);
  });

  testWidgets('feed-video/quiet: the option of iOS for the videos', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final posts = _Posts();
    await tester.pumpMono(posts('One'));
    await tester.look();
    expect(posts.playing, isEmpty);
    expect(icon, findsOneWidget);
  });

  testWidgets('feed-video/quiet: in a low picture, the length does not show below the information', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(
      posts(
        'Low',
        ratio: MonoImageFrameRatio.wide,
        dataSaver: true,
        duration: const Duration(seconds: 45),
        information: const [Text('Alex Kim'), Text('New bags are available.')],
      ),
    );
    await tester.look();
    expect(tester.getRect(find.text('0:45')).overlaps(tester.getRect(pictureOf('Low'))), isFalse);
    expect(tester.semanticsOf(play).hint, '0:45');
  });

  testWidgets('feed-video/quiet: a change of the option while the video plays', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(posts('One'));
    await tester.look();
    await tester.pumpMono(posts('One', dataSaver: true));
    await tester.look();
    expect(posts.playing, isEmpty);
    await tester.pumpMono(posts('One'));
    await tester.look();
    expect(posts.playing, ['One']);
  });

  testWidgets('feed-video/press: a press, Space, and Enter pause and play, and the icon shows', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(posts('One'));
    await tester.look();
    await tester.tap(pause);
    await tester.next();
    expect(posts.playing, isEmpty);
    expect(icon, findsOneWidget);
    expect(posts.events, ['play One', 'pause One']);
    focusIn(tester, play);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.next();
    expect(posts.playing, ['One']);
    expect(icon, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.next();
    expect(posts.playing, isEmpty);
  });

  testWidgets('feed-video/press: a press on a video of the page stops the video that plays', (tester) async {
    final posts = _Posts();
    MonoFeedVideo low(String label) => posts(label, ratio: MonoImageFrameRatio.wide);
    await tester.pumpMono(Column(children: [low('One'), low('Two')]));
    await tester.look();
    final other = posts.playing.single == 'One' ? 'Two' : 'One';
    await tester.tap(find.descendant(of: post(other), matching: play));
    await tester.look();
    expect(posts.playing, [other]);
    expect(posts[other].count('play'), 1);
  });

  testWidgets('feed-video/sound: the option stays for each video after it', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts), alignment: null);
    await tester.look();
    await tester.tap(soundOn.first);
    await tester.look();
    expect(posts['Post 0'].calls.last, 'muted false');
    expect(soundOff, findsWidgets);
    await swipe(tester);
    await swipe(tester);
    expect(posts['Post 3'].calls.first, 'muted false');
    // A different item with sound stops the video, and the play icon shows.
    final sound = FakeSound();
    addTearDown(sound.dispose);
    await tester.pumpMono(
      Column(
        children: [
          Expanded(child: feed(posts)),
          MonoAudioPlayer(label: 'Voice note', playback: sound),
        ],
      ),
      alignment: null,
    );
    await tester.look();
    await tester.tap(find.bySemanticsLabel('Play audio'));
    await tester.look();
    expect(posts.playing, isEmpty);
    expect(icon, findsWidgets);
  });

  testWidgets('feed-video/progress: the video starts again, and the line shows the time from the left', (tester) async {
    for (final direction in TextDirection.values) {
      final posts = _Posts();
      final label = 'Loop $direction';
      await tester.pumpMono(posts(label), around: Around(direction: direction));
      await tester.look();
      posts[label].playTo(2);
      await tester.next();
      final picture = tester.getRect(pictureOf(label));
      final line = tester.getRect(
        find.descendant(of: find.byType(FractionallySizedBox), matching: find.byType(ColoredBox)),
      );
      expect(line.left, picture.left);
      expect(line.width, closeTo(picture.width / 4, 0.1));
      expect(line.height, 2);
      expect(line.bottom, picture.bottom);
      posts[label].end();
      await tester.next();
      await tester.next();
      expect(posts[label].state.position, Duration.zero);
      expect(posts.playing, [label]);
      expect(posts.events, ['play $label']);
    }
  });

  testWidgets('feed-video/scrim: the texts and the controls have a contrast of 4.5 on a white picture', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(
      posts(
        'One',
        heading: const Text('For you'),
        information: const [Text('Alex Kim')],
        actions: [MonoFeedAction(label: 'Save', count: '12', icon: const MonoIcon(MonoIcons.save), onPressed: () {})],
      ),
    );
    await tester.look();
    final box = tester.getRect(pictureOf('One'));
    // The shades only, on white.
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..drawRect(Offset.zero & box.size, Paint()..color = const Color(0xFFFFFFFF));
    for (final shade in find.byType(CustomPaint).evaluate()) {
      final painter = (shade.widget as CustomPaint).painter;
      if (painter is! EdgeShade && painter is! ActionsShade) continue;
      final render = shade.renderObject! as RenderBox;
      canvas.save();
      final place = render.localToGlobal(Offset.zero) - box.topLeft;
      canvas.translate(place.dx, place.dy);
      painter!.paint(canvas, render.size);
      canvas.restore();
    }
    final picture = recorder.endRecording();
    late ByteData pixels;
    await tester.runAsync(() async {
      final image = await picture.toImage(box.width.ceil(), box.height.ceil());
      pixels = (await image.toByteData())!;
      image.dispose();
    });
    picture.dispose();
    void check(Finder part) {
      final rect = tester.getRect(part).shift(-box.topLeft);
      for (final place in [rect.topLeft, rect.topRight, rect.center, rect.bottomLeft, rect.bottomRight]) {
        final x = place.dx.clamp(0, box.width - 1).floor(), y = place.dy.clamp(0, box.height - 1).floor();
        final at = 4 * (y * box.width.ceil() + x);
        final color = Color.fromARGB(255, pixels.getUint8(at), pixels.getUint8(at + 1), pixels.getUint8(at + 2));
        expect(1.05 / (color.computeLuminance() + 0.05), greaterThanOrEqualTo(4.5), reason: '$part $place');
      }
    }

    check(find.text('For you'));
    check(byGlyph(MonoIcons.mute));
    check(find.text('Alex Kim'));
    check(byGlyph(MonoIcons.save));
    check(find.text('12'));
  });

  final actions = [
    for (final name in ['Save', 'Comments', 'Share'])
      MonoFeedAction(label: name, count: '12', icon: const MonoIcon(MonoIcons.share), onPressed: () {}),
  ];

  testWidgets('feed-video/layout: on a phone from edge to edge, with the actions on the picture', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts, build: (i) => posts('Post $i', actions: actions)), alignment: null);
    await tester.look();
    expect(tester.getRect(pictureOf('Post 0')), Offset.zero & Windows.phone);
    expect(tester.widget<ClipRRect>(pictureOf('Post 0')).borderRadius, BorderRadius.zero);
    final share = tester.getRect(find.bySemanticsLabel('Share').first);
    expect(share.right, Windows.phone.width - 6);
    expect(share.bottom, Windows.phone.height - 96);
    // The video fills the screen.
    expect(tester.getSize(film.first).height, 844);
  });

  testWidgets('feed-video/layout: a video that is not 9:16 shows complete in a feed on a phone', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(
      feed(posts, build: (i) => posts('Post $i', ratio: MonoImageFrameRatio.square, aspectRatio: 1)),
      alignment: null,
    );
    await tester.look();
    expect(tester.getSize(film.first), const Size(390, 390));
  });

  testWidgets('feed-video/layout: in a wide window, one column at the center and the actions next to it', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      final posts = _Posts();
      await tester.pumpMono(
        feed(posts, build: (i) => posts('Post $i', actions: actions)),
        around: wide.copyWith(direction: direction),
        alignment: null,
      );
      await tester.look();
      final picture = tester.getRect(pictureOf('Post 0'));
      expect(picture.center.dx, closeTo(640, 0.1));
      expect(picture.height, 800 - 32);
      expect(picture.width / picture.height, closeTo(9 / 16, 0.001));
      expect(tester.widget<ClipRRect>(pictureOf('Post 0')).borderRadius, isNot(BorderRadius.zero));
      final share = tester.getRect(find.bySemanticsLabel('Share').first);
      expect(share.bottom, closeTo(picture.bottom - 20, 0.1));
      direction == TextDirection.ltr
          ? expect(share.left, closeTo(picture.right + 12, 0.1))
          : expect(share.right, closeTo(picture.left - 12, 0.1));
    }
  });

  testWidgets('feed-video/layout: from 768 px, also on a tablet, the picture is one column', (tester) async {
    for (final (size, isColumn) in [
      (const Size(767, 1024), false),
      (const Size(768, 1024), true),
      (Windows.tablet, true),
    ]) {
      final posts = _Posts();
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(
        feed(posts, build: (i) => posts('Post $i', actions: actions)),
        around: Around(size: size),
        alignment: null,
      );
      await tester.look();
      final picture = tester.getRect(pictureOf('Post 0'));
      final share = tester.getRect(find.bySemanticsLabel('Share').first);
      expect(share.left >= picture.right, isColumn, reason: 'the actions are next to the picture: $size');
      expect(picture.width == size.width, !isColumn, reason: 'the picture goes from edge to edge: $size');
      expect(picture.center.dx, closeTo(size.width / 2, 0.6), reason: '$size');
    }
  });

  testWidgets('feed-video/layout: in a wide window, the video and its heading stay out of the status bar', (
    tester,
  ) async {
    for (final size in [Windows.tablet, Windows.tablet.flipped]) {
      final posts = _Posts();
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(
        feed(posts, build: (i) => posts('Post $i', actions: actions)),
        around: Around(size: size, padding: const EdgeInsets.only(top: 32, bottom: 20)),
        alignment: null,
      );
      await tester.look();
      final picture = tester.getRect(pictureOf('Post 0'));
      expect(picture.top, greaterThanOrEqualTo(32 + 16 - 0.1));
      expect(picture.bottom, lessThanOrEqualTo(size.height - 20 - 16 + 0.1));
      expect(tester.getRect(find.bySemanticsLabel('Share').first).bottom, closeTo(picture.bottom - 20, 0.1));
    }
  });

  testWidgets('feed-video/layout: with no feed, a low picture has the actions next to it, and the ratios are correct', (
    tester,
  ) async {
    for (final (ratio, isNext) in [
      (MonoImageFrameRatio.square, true),
      (MonoImageFrameRatio.wide, true),
      (MonoImageFrameRatio.portrait, false),
      (MonoImageFrameRatio.story, false),
    ]) {
      final posts = _Posts();
      await tester.pumpMono(posts('$ratio', ratio: ratio, actions: actions));
      await tester.look();
      final picture = tester.getRect(pictureOf('$ratio'));
      expect(picture.width / picture.height, closeTo(ratio.value, 0.001));
      final share = tester.getRect(find.bySemanticsLabel('Share'));
      expect(share.left >= picture.right, isNext);
      expect(share.right, lessThanOrEqualTo(390));
    }
  });

  testWidgets('feed-video/layout: next to a low picture, the actions do not start above the picture', (tester) async {
    for (final ratio in [MonoImageFrameRatio.wide, MonoImageFrameRatio.square]) {
      for (final density in MonoDensity.values) {
        for (final direction in TextDirection.values) {
          for (final textSize in [1.0, 2.0]) {
            for (final width in [220.0, 288.0, 358.0, 700.0]) {
              for (final information in [
                const <Widget>[],
                const [Text('Alex Kim')],
              ]) {
                final posts = _Posts();
                await tester.pumpMono(const SizedBox());
                await tester.pumpMono(
                  SizedBox(
                    width: width,
                    child: posts('Low', ratio: ratio, actions: actions, information: information),
                  ),
                  around: Around(
                    size: width > 390 ? Windows.desktop : Windows.phone,
                    density: density,
                    direction: direction,
                    textSize: textSize,
                  ),
                );
                await tester.look();
                final picture = tester.getRect(pictureOf('Low')), all = tester.getRect(post('Low'));
                final first = tester.getRect(find.bySemanticsLabel('Save'));
                final last = tester.getRect(find.bySemanticsLabel('Share'));
                final reason = '$ratio, $density, $direction, $textSize, $width px: $first $last next to $picture';
                expect(picture.top, all.top, reason: reason);
                expect(first.top, greaterThanOrEqualTo(picture.top - 0.01), reason: reason);
                expect(last.bottom, lessThanOrEqualTo(all.bottom + 0.01), reason: reason);
                // With the space for it, the last action keeps its distance from the bottom edge.
                if (first.top > picture.top + 0.01) {
                  expect(all.bottom - last.bottom, moreOrLessEquals(20, epsilon: 0.01), reason: reason);
                }
              }
            }
          }
        }
      }
    }
  });

  testWidgets('feed-video/layout: in a narrow feed of a wide window, the actions do not start above a low picture', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      for (final (size, textSize) in [
        (const Size(400, 700), 1.0),
        (const Size(400, 700), 2.0),
        (const Size(400, 200), 1.0),
        (const Size(400, 120), 1.0),
      ]) {
        final posts = _Posts();
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox.fromSize(
              size: size,
              child: feed(
                posts,
                build: (i) => posts('Post $i', ratio: MonoImageFrameRatio.wide, actions: actions),
              ),
            ),
          ),
          around: wide.copyWith(direction: direction, textSize: textSize),
          alignment: null,
        );
        await tester.look();
        final picture = tester.getRect(pictureOf('Post 0'));
        final first = tester.getRect(find.bySemanticsLabel('Save').first);
        final last = tester.getRect(find.bySemanticsLabel('Share').first);
        final reason = '$size, $direction, $textSize: $first $last next to $picture';
        expect(last.bottom, lessThanOrEqualTo(size.height - 16 + 0.01), reason: reason);
        if (last.bottom - picture.top + 0.01 < size.height - 16 - picture.top) {
          expect(first.top, moreOrLessEquals(picture.top, epsilon: 0.01), reason: reason);
        }
        direction == TextDirection.ltr
            ? expect(last.left, greaterThanOrEqualTo(picture.right + 12 - 0.01), reason: reason)
            : expect(last.right, lessThanOrEqualTo(picture.left - 12 + 0.01), reason: reason);
      }
    }
  });

  final long = 'The workshop makes each bag by hand. ' * 90;

  testWidgets('feed-video/layout: a long information ends below the top row and scrolls with the arrow keys', (
    tester,
  ) async {
    final posts = _Posts();
    await tester.pumpMono(
      feed(
        posts,
        build: (i) => posts('Post $i', heading: const Text('Top'), information: [Text(long)]),
      ),
      alignment: null,
    );
    await tester.look();
    final text = find.text(long).first;
    expect(tester.getRect(text).top, greaterThan(tester.getRect(find.text('Top').first).bottom));
    final before = tester.getRect(text).top;
    focusIn(tester, text);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(tester.getRect(text).top, before - 44);
    expect(posts.playing, ['Post 0']);
    expect(find.bySemanticsLabel('Information'), findsWidgets);
    // A press on the text is a press on the picture.
    await tester.tap(find.byType(FeedInformation).first);
    await tester.look();
    expect(posts.playing, isEmpty);
  });

  testWidgets('feed-video/layout: a screen reader knows the name of a long information with the focus', (tester) async {
    final posts = _Posts();
    Future<void> show(String text) async {
      await tester.pumpMono(feed(posts, build: (i) => posts('Post $i', information: [Text(text)])), alignment: null);
      await tester.look();
    }

    final focusable = find.semantics.byPredicate(
      (node) => node.flagsCollection.isFocused != ui.Tristate.none && node.label == 'Information',
    );
    final focused = find.semantics.byPredicate((node) => node.flagsCollection.isFocused == ui.Tristate.isTrue);
    await show(long);
    expect(focusable, findsWidgets);
    expect(focused, findsNothing);
    focusIn(tester, find.text(long).first);
    // The first frame moves the focus, and the second one shows it.
    await tester.pump();
    await tester.pump();
    expect(focused, findsOne);
    expect(focused.evaluate().single.label, 'Information');
    // A short one needs no focus, because all of it shows.
    await show('Alex Kim');
    expect(focusable, findsNothing);
  });

  testWidgets('feed-video/layout: a drag past the end of a long information goes to the next post', (tester) async {
    final posts = _Posts();
    final positions = <int>[];
    await tester.pumpMono(
      feed(
        posts,
        onIndexChanged: positions.add,
        build: (i) => posts('Post $i', information: [Text(long)]),
      ),
      alignment: null,
    );
    await tester.look();
    await tester.drag(find.byType(FeedInformation).first, const Offset(0, -300));
    await tester.look();
    expect(positions, isEmpty);
    await tester.fling(find.byType(FeedInformation).first, const Offset(0, -500), 4000);
    await tester.look();
    await tester.drag(find.byType(FeedInformation).first, const Offset(0, -300));
    await tester.look();
    expect(positions, [1]);
  });

  testWidgets('feed-video/layout: the bars of the system do not cover the parts', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(
      feed(
        posts,
        build: (i) =>
            posts('Post $i', heading: const Text('Top'), information: const [Text('Alex Kim')], actions: actions),
      ),
      around: const Around(padding: EdgeInsets.fromLTRB(0, 50, 0, 34)),
      alignment: null,
    );
    await tester.look();
    expect(tester.getRect(pictureOf('Post 0')).size, Windows.phone);
    expect(tester.getRect(find.text('Top').first).top, greaterThan(50));
    expect(tester.getRect(find.text('Alex Kim').first).bottom, closeTo(844 - 34 - 20, 0.1));
  });

  testWidgets('feed-video/waiting: the poster or the last picture stays, and the spinner shows', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(posts('One', seconds: null, poster: _photo), settle: false);
    await tester.next();
    await tester.next();
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(Spinner), findsOneWidget);
    expect(posts['One'].count('play'), 1);
    posts['One']
      ..send(const MonoPlaybackState(duration: Duration(seconds: 9), isPlaying: true))
      ..playTo(1);
    await tester.next();
    expect(find.byType(Image), findsNothing);
    expect(find.byType(Spinner), findsNothing);
    posts['One'].send(posts['One'].state.copyWith(isWaiting: true));
    await tester.next();
    expect(find.byType(Spinner), findsOneWidget);
    expect(film, findsOneWidget);
  });

  testWidgets('feed-video/failed: the problem and Try again at the same size, and the other posts continue', (
    tester,
  ) async {
    final messages = listen(tester);
    final posts = _Posts();
    await tester.pumpMono(feed(posts), alignment: null);
    await tester.look();
    final size = tester.getSize(pictureOf('Post 0'));
    posts['Post 0'].playTo(4);
    await tester.next();
    posts['Post 0'].fail();
    await tester.look();
    expect(posts.events.last, 'error Post 0');
    expect(messages, ['Cannot play this video']);
    expect(tester.getSize(pictureOf('Post 0')), size);
    // The picture is not a control.
    final plays = posts['Post 0'].count('play');
    await tester.tapAt(const Offset(195, 600));
    await tester.next();
    expect(posts['Post 0'].count('play'), plays);
    await tester.tap(retry);
    await tester.look();
    expect(posts['Post 0'].count('load'), 1);
    expect(posts.playing, ['Post 0']);
    expect(posts['Post 0'].state.position, const Duration(seconds: 4));
    posts['Post 0'].fail();
    await tester.look();
    await swipe(tester);
    expect(posts.playing, ['Post 1']);
    // Try again after the post was out of view.
    await tester.fling(find.byType(PageView), const Offset(0, 400), 1500);
    await tester.look();
    await tester.tap(retry);
    await tester.look();
    expect(posts.playing, ['Post 0']);
  });

  testWidgets('feed-video/failed: Try again is available with a long text in a low picture', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(
      posts('Low', ratio: MonoImageFrameRatio.wide, heading: const Text('Top'), information: [Text(long)]),
      around: const Around(size: Windows.narrow, textSize: 2),
    );
    await tester.look();
    posts['Low'].fail();
    await tester.look();
    await tester.ensureVisible(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.look();
    expect(posts['Low'].count('load'), 1);
    expect(posts.playing, ['Low']);
  });

  testWidgets('feed-video/feed: one post at a time, and only the posts at its sides load', (tester) async {
    final posts = _Posts();
    final positions = <int>[];
    await tester.pumpMono(feed(posts, onIndexChanged: positions.add), alignment: null);
    await tester.look();
    expect(posts.made.keys, ['Post 0', 'Post 1']);
    expect(positions, isEmpty);
    await tester.drag(find.byType(PageView), const Offset(0, -300));
    await tester.look();
    expect(tester.getRect(post('Post 0')).top, 0);
    expect(positions, isEmpty);
    await swipe(tester);
    expect(tester.getRect(post('Post 1')).top, 0);
    expect(posts.made.keys, ['Post 0', 'Post 1', 'Post 2']);
    expect(positions, [1]);
    expect(posts.playing, ['Post 1']);
  });

  testWidgets('feed-video/feed: the arrow keys go to the posts, and the focus goes with them', (tester) async {
    final posts = _Posts();
    final positions = <int>[];
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(
      MonoVideoFeed(
        label: 'For you',
        focusNode: node,
        autofocus: true,
        onIndexChanged: positions.add,
        children: [for (var i = 0; i < 5; i++) posts('Post $i')],
      ),
      alignment: null,
    );
    await tester.look();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.look();
    expect(positions, [1]);
    expect(node.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    // Two quick keys go two posts forward.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.look();
    expect(positions.last, 3);
    expect(posts.playing, ['Post 3']);
    expect(hasFocus(tester, find.descendant(of: post('Post 3'), matching: pause)), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.look();
    expect(posts.playing, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.look();
    expect(positions.last, 2);
    // The next post failed. The focus is then on Try again.
    posts['Post 1'].fail();
    await tester.look();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.look();
    expect(hasFocus(tester, retry), isTrue);
  });

  testWidgets('feed-video/feed: the Tab key stays in the post in view', (tester) async {
    final posts = _Posts();
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(
      Column(
        children: [
          Expanded(child: feed(posts)),
          MonoButton(onPressed: () {}, focusNode: node, child: const Text('Below')),
        ],
      ),
      alignment: null,
    );
    await tester.look();
    await swipe(tester);
    // The feed, the picture, the sound, and then the control below the feed.
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(tester.getRect(post('Post 1')).top, 0, reason: '$i');
    }
    expect(node.hasPrimaryFocus, isTrue);
  });

  testWidgets('feed-video/feed: a text field keeps the arrow keys', (tester) async {
    final posts = _Posts();
    final positions = <int>[];
    await tester.pumpMono(
      feed(
        posts,
        onIndexChanged: positions.add,
        build: (i) => posts('Post $i', information: [if (i == 0) const MonoTextField(label: 'Comment')]),
      ),
      alignment: null,
    );
    await tester.look();
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.look();
    expect(positions, isEmpty);
  });

  testWidgets('feed-video/role: a heading that wants all the space keeps its own height', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(
      feed(
        posts,
        build: (i) => posts(
          'Post $i',
          heading: Align(
            alignment: AlignmentDirectional.centerStart,
            child: MonoIconButton(label: 'Back', icon: const MonoIcon(MonoIcons.chevronRight), onPressed: () {}),
          ),
          information: const [Text('Alex Kim')],
        ),
      ),
      alignment: null,
    );
    await tester.look();
    final information = tester.getRect(find.text('Alex Kim').hitTestable());
    final back = tester.getRect(find.bySemanticsLabel('Back').hitTestable());
    expect(back.bottom, lessThan(100));
    expect(back.left, lessThan(40));
    expect(information.top, greaterThan(400));
    expect(tester.takeException(), isNull);
  });

  /// The color of the lines of the icon [glyph] on the screen.
  Color colorOf(WidgetTester tester, Finder glyph) {
    late Color color;
    expect(
      find.descendant(of: glyph, matching: find.byType(CustomPaint)),
      paints..something((method, arguments) {
        if (method != #drawPath) return false;
        color = (arguments.last as Paint).color;
        return true;
      }),
    );
    return color;
  }

  testWidgets('feed-video/scrim: an icon button in the heading has the color of the sound button', (tester) async {
    for (final variant in [MonoIconButtonVariant.ghost, MonoIconButtonVariant.outline]) {
      for (final brightness in Brightness.values) {
        final posts = _Posts();
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          posts(
            'One',
            heading: MonoIconButton(
              label: 'Back',
              icon: const MonoIcon(MonoIcons.back),
              variant: variant,
              onPressed: () {},
            ),
          ),
          around: wide.copyWith(brightness: brightness),
        );
        await tester.look();
        final media = tester.monoAt(find.byType(MonoIconButton)).color;
        final reason = '$variant, $brightness';
        expect(colorOf(tester, byGlyph(MonoIcons.back)), media.mediaFg, reason: reason);
        expect(colorOf(tester, byGlyph(MonoIcons.mute)), media.mediaFg, reason: reason);
        // The fill of the hover and the focus ring are those of a control on a picture.
        Color? fill() =>
            (tester
                    .widget<SmoothBox>(
                      find.descendant(of: find.byType(MonoIconButton), matching: find.byType(SmoothBox)),
                    )
                    .decoration)
                .color;
        final mouse = await tester.hover(find.byType(MonoIconButton));
        await tester.pumpAndSettle();
        expect(fill(), media.mediaHover, reason: reason);
        expect(
          tester
              .widget<FocusRing>(find.descendant(of: find.byType(MonoIconButton), matching: find.byType(FocusRing)))
              .form,
          FocusRingForm.media,
          reason: reason,
        );
        await mouse.moveTo(Offset.zero);
        await mouse.removePointer();
      }
    }
  });

  testWidgets('feed-video/scrim: a menu that opens from the heading is not on the picture', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(
      posts(
        'One',
        heading: MonoPopover(
          title: 'Feeds',
          contentBuilder: (context, close) =>
              MonoIconButton(label: 'Search', icon: const MonoIcon(MonoIcons.search), onPressed: () {}),
          builder: (context, controller) => MonoIconButton(
            label: 'Feeds',
            icon: const MonoIcon(MonoIcons.back),
            tooltip: false,
            onPressed: controller.toggle,
          ),
        ),
      ),
      around: wide,
    );
    await tester.look();
    await tester.tap(find.bySemanticsLabel('Feeds'));
    await tester.pumpAndSettle();
    final color = tester.monoAt(byGlyph(MonoIcons.search)).color;
    expect(colorOf(tester, byGlyph(MonoIcons.back)), color.mediaFg);
    expect(colorOf(tester, byGlyph(MonoIcons.search)).toARGB32(), color.fg.toARGB32());
  });

  testWidgets('feed-video/layout: an icon button in the heading is as far from its edge as the sound button', (
    tester,
  ) async {
    for (final density in MonoDensity.values) {
      for (final direction in TextDirection.values) {
        for (final size in MonoButtonSize.values) {
          for (final textSize in [1.0, 2.0]) {
            final posts = _Posts();
            await tester.pumpMono(const SizedBox());
            await tester.pumpMono(
              posts(
                'One',
                heading: MonoIconButton(
                  label: 'Back',
                  icon: const MonoIcon(MonoIcons.back),
                  size: size,
                  onPressed: () {},
                ),
              ),
              around: Around(density: density, direction: direction, textSize: textSize),
            );
            await tester.look();
            final picture = tester.getRect(pictureOf('One'));
            // The icons themselves, not their buttons.
            final back = tester.getRect(byGlyph(MonoIcons.back)), sound = tester.getRect(byGlyph(MonoIcons.mute));
            final (first, last) = direction == TextDirection.ltr ? (back, sound) : (sound, back);
            final reason = '$density, $direction, $size, $textSize: $back $sound in $picture';
            if (density == MonoDensity.touch && size == MonoButtonSize.lg) {
              // The button is larger than the sound button. The picture does not cut its focus ring.
              final button = tester.getRect(find.byType(MonoIconButton));
              final space = direction == TextDirection.ltr ? button.left - picture.left : picture.right - button.right;
              expect(space, 4, reason: reason);
              continue;
            }
            expect(
              first.center.dx - picture.left,
              moreOrLessEquals(picture.right - last.center.dx, epsilon: 0.01),
              reason: reason,
            );
            expect(back.center.dy, moreOrLessEquals(sound.center.dy, epsilon: 0.51), reason: reason);
          }
        }
      }
    }
  });

  testWidgets('feed-video/layout: a text, a control with two names, and a button with a fill keep the start space', (
    tester,
  ) async {
    for (final heading in <Widget>[
      const Text('For you'),
      MonoIconButton(
        label: 'Back',
        icon: const MonoIcon(MonoIcons.back),
        variant: MonoIconButtonVariant.round,
        onPressed: () {},
      ),
      MonoSegmentedControl<int>(
        label: 'Feed',
        block: false,
        segments: const [
          MonoSegment(value: 0, label: 'A'),
          MonoSegment(value: 1, label: 'B'),
        ],
        value: 0,
        onChanged: (_) {},
      ),
    ]) {
      final posts = _Posts();
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(posts('One', heading: heading));
      await tester.look();
      final start = tester.getRect(find.byWidget(heading)).left - tester.getRect(pictureOf('One')).left;
      expect(start, 14, reason: '$heading');
    }
  });

  for (final ratio in [0 / 0, 0.0, double.infinity]) {
    testWidgets('feed-video/size: a library that gives the ratio $ratio before the load gives no error', (
      tester,
    ) async {
      final posts = _Posts();
      await tester.pumpMono(feed(posts, build: (i) => posts('Post $i', aspectRatio: ratio)), alignment: null);
      await tester.look();
      expect(tester.takeException(), isNull);
      expect(film, findsWidgets);
    });
  }

  testWidgets('feed-video/feed: one turn of a wheel goes to the next post', (tester) async {
    final posts = _Posts();
    final positions = <int>[];
    await tester.pumpMono(feed(posts, onIndexChanged: positions.add), around: wide, alignment: null);
    await tester.look();
    final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(tester.getCenter(find.byType(PageView)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 40)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 40)));
    await tester.look();
    expect(positions, [1]);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -40)));
    await tester.look();
    expect(positions, [1, 0]);
  });

  testWidgets('feed-video/feed: the feed stays at its post when the app adds and removes posts', (tester) async {
    final posts = _Posts();
    final positions = <int>[];
    Future<void> show(List<String> labels) async {
      await tester.pumpMono(
        MonoVideoFeed(
          label: 'For you',
          onIndexChanged: positions.add,
          children: [for (final label in labels) posts(label)],
        ),
        alignment: null,
      );
      expect(tester.takeException(), isNull);
      await tester.look();
    }

    await show(['A', 'B', 'C']);
    await swipe(tester);
    expect(posts.playing, ['B']);
    posts['B'].playTo(3);
    await tester.next();
    await show(['X', 'Y', 'A', 'B', 'C']);
    expect(tester.getRect(post('B')).top, 0);
    expect(posts.playing, ['B']);
    expect(posts.made['B'], hasLength(1));
    expect(posts['B'].count('play'), 1);
    expect(positions, [1, 3]);
    await show(['B', 'C']);
    expect(tester.getRect(post('B')).top, 0);
    expect(positions, [1, 3, 0]);
    // The post in view goes away: the next one takes its place.
    await show(['C']);
    expect(posts.playing, ['C']);
    await show([]);
    expect(posts.playing, isEmpty);
  });

  testWidgets('feed-video/target: 44 px in the two densities, and the number is a part of the target', (tester) async {
    for (final density in MonoDensity.values) {
      var saves = 0;
      final posts = _Posts();
      await tester.pumpMono(
        posts(
          '$density',
          actions: [
            MonoFeedAction(
              label: 'Save',
              count: '1.2K',
              icon: const MonoIcon(MonoIcons.save),
              onPressed: () => saves++,
            ),
          ],
        ),
        around: Around(density: density),
      );
      await tester.look();
      expect(tester.getSize(soundOn).shortestSide, greaterThanOrEqualTo(44));
      expect(tester.getSize(find.bySemanticsLabel('Save')).shortestSide, greaterThanOrEqualTo(44));
      await tester.tap(find.text('1.2K'));
      expect(saves, 1);
      // The corner of the picture is the picture.
      await tester.tapAt(tester.getRect(pictureOf('$density')).centerLeft + const Offset(2, 0));
      await tester.look();
      expect(posts.playing, isEmpty);
    }
  });

  // n/a feed-video/forced-colors: the platforms of Flutter have no forced colors.

  Widget save({required bool pressed, VoidCallback? onPressed}) => MonoFeedAction(
    label: 'Save',
    icon: const MonoIcon(MonoIcons.save),
    pressedIcon: const MonoIcon(MonoIcons.saveFilled),
    pressed: pressed,
    onPressed: onPressed ?? () {},
  );
  double scaleOf(WidgetTester tester, Finder icon) =>
      tester.widget<Transform>(find.ancestor(of: icon, matching: find.byType(Transform)).first).transform.storage[0];

  testWidgets('feed-video/motion: an icon grows from 0.8, and the filled icon of Save from 0', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(posts('One', actions: [save(pressed: false)]));
    await tester.look();
    await tester.tap(soundOn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(scaleOf(tester, byGlyph(MonoIcons.volume)), inExclusiveRange(0.8, 1));
    await tester.pumpAndSettle();
    await tester.pumpMono(posts('One', actions: [save(pressed: true)]), settle: false);
    await tester.pump(const Duration(milliseconds: 16));
    expect(scaleOf(tester, byGlyph(MonoIcons.saveFilled)), lessThan(0.7));
    await tester.pumpAndSettle();
    expect(scaleOf(tester, byGlyph(MonoIcons.saveFilled)), closeTo(1, 0.01));
  });

  testWidgets('feed-video/motion: with reduced motion, an arrow key shows the post immediately, and nothing scales', (
    tester,
  ) async {
    final posts = _Posts();
    await tester.pumpMono(
      MonoVideoFeed(label: 'For you', autofocus: true, children: [for (var i = 0; i < 3; i++) posts('Post $i')]),
      around: const Around(reducedMotion: true),
      alignment: null,
    );
    await tester.look();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(tester.getRect(post('Post 1')).top, 0);
    await tester.tap(play.hitTestable());
    await tester.look();
    final finger = await tester.startGesture(tester.getCenter(soundOn.hitTestable()));
    await tester.pump(const Duration(milliseconds: 300));
    for (final transform in tester.widgetList<Transform>(
      find.descendant(of: find.byType(PressScale), matching: find.byType(Transform)),
    )) {
      expect(transform.transform.storage[0], 1);
    }
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('feed-video/moment: a press emits press, the sound and Save emit toggle, and a scroll emits nothing', (
    tester,
  ) async {
    final moments = <MonoMomentEvent>[];
    final posts = _Posts();
    var isSaved = false;
    await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) => feed(
          posts,
          build: (i) => posts(
            'Post $i',
            actions: [
              save(pressed: isSaved, onPressed: () => setState(() => isSaved = !isSaved)),
              MonoFeedAction(label: 'Share', icon: const MonoIcon(MonoIcons.share), onPressed: () {}),
            ],
          ),
        ),
      ),
      moments: moments,
      alignment: null,
    );
    await tester.look();
    await swipe(tester);
    expect(moments, isEmpty);
    for (final control in [pause, play, soundOn, soundOff]) {
      await tester.tap(control.hitTestable().first);
      await tester.look();
    }
    for (final label in ['Save', 'Save', 'Share']) {
      await tester.tap(find.bySemanticsLabel(label).hitTestable());
      await tester.look();
    }
    expect(
      [for (final event in moments) (event.moment, event.variant)],
      [
        (MonoMoment.press, null),
        (MonoMoment.press, null),
        (MonoMoment.toggle, 'on'),
        (MonoMoment.toggle, 'off'),
        (MonoMoment.toggle, 'on'),
        (MonoMoment.toggle, 'off'),
        (MonoMoment.press, null),
      ],
    );
    expect(moments.map((event) => event.source).toSet(), {'feed-video'});
  });

  testWidgets('the post disposes each video that it made', (tester) async {
    final posts = _Posts();
    await tester.pumpMono(feed(posts), alignment: null);
    await tester.look();
    await tester.pumpMono(const SizedBox());
    await tester.look();
    expect(posts.made.values.expand((videos) => videos).every((video) => video.isDisposed), isTrue);
  });

  const text = 'A very long name for the feed of the workshop';
  Widget sample(void Function(FakeVideo video) change, {MonoImageFrameRatio ratio = MonoImageFrameRatio.story}) {
    final posts = _Posts();
    return MonoFeedVideo(
      label: 'Post',
      ratio: ratio,
      createPlayback: () {
        final video = posts('Post').createPlayback() as FakeVideo;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!video.isDisposed) change(video);
        });
        return video;
      },
      heading: const Text(text),
      information: [
        const MonoIdentityLine(name: 'A person with a very long name in the workshop'),
        const Text('New travel bags are available. We make each bag by hand in the workshop.'),
        MonoButton(size: MonoButtonSize.sm, onPressed: () {}, child: const Text('Travel bag')),
      ],
      actions: [
        MonoFeedAction(label: 'Save', count: '1.2K', icon: const MonoIcon(MonoIcons.save), onPressed: () {}),
        MonoFeedAction(label: 'Comments', count: '12.8K', icon: const MonoIcon(MonoIcons.comment), onPressed: () {}),
        MonoFeedAction(label: 'Share', icon: const MonoIcon(MonoIcons.share), onPressed: () {}),
      ],
    );
  }

  final samples = <String, WidgetBuilder>{
    'plays': (_) => sample((_) {}),
    'low': (_) => sample((_) {}, ratio: MonoImageFrameRatio.wide),
    'failed': (_) => sample((video) => video.fail(), ratio: MonoImageFrameRatio.square),
    'feed': (_) => SizedBox(
      height: 390,
      child: MonoVideoFeed(label: 'For you', children: [sample((_) {})]),
    ),
  };
  sizeTests('feed-video', samples);
  targetTests('feed-video', samples);
  contrastTests('feed-video', {
    ...samples,
    // A part of a long text is below the edge of a low picture.
    'low': (_) => _Posts()(
      'Low',
      ratio: MonoImageFrameRatio.wide,
      heading: const Text('For you'),
      information: const [Text('Alex Kim')],
    ),
  });
}

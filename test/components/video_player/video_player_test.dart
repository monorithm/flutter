import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/press_scale.dart';
import 'package:monorithm_ui/src/base/scrubber.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/video_player/video_captions.dart';
import 'package:monorithm_ui/src/components/video_player/video_center.dart';
import 'package:monorithm_ui/src/components/video_player/video_timeline.dart';
import 'package:monorithm_ui/src/base/pointer_gate.dart';
import 'package:monorithm_ui/src/components/video_player/video_view.dart';

import '../../base/announcements.dart';
import '../../base/fake_playback.dart';
import '../../common/common_tests.dart';

extension on WidgetTester {
  /// The video told its state, and the next frame shows it.
  Future<void> next() async {
    await idle();
    await pump();
  }
}

/// One player and what the app gets from it.
class _Player {
  _Player([FakeVideo? video]) : video = video ?? FakeVideo() {
    addTearDown(() {
      if (!this.video.isDisposed) this.video.dispose();
    });
  }

  final FakeVideo video;
  final List<String> events = [];

  Widget call({
    String label = 'How we make a bag',
    MonoVideoPlayback? playback,
    bool hasSource = true,
    ImageProvider? poster,
    Duration? duration,
    bool hasCaptions = false,
    bool initialCaptions = false,
    Locale? captionsLocale,
    VoidCallback? onFloat,
    double? width,
  }) => SizedBox(
    width: width,
    child: MonoVideoPlayer(
      key: ValueKey(label),
      label: label,
      playback: hasSource ? playback ?? video : null,
      poster: poster,
      duration: duration,
      hasCaptions: hasCaptions,
      initialCaptions: initialCaptions,
      captionsLocale: captionsLocale,
      onPictureInPicture: onFloat,
      onCaptionsChanged: (isOn) => events.add('captions $isOn'),
      onFullScreenChanged: (isFull) => events.add('full $isFull'),
      onPlay: () => events.add('play'),
      onPause: () => events.add('pause'),
      onEnded: () => events.add('ended'),
      onError: () => events.add('error'),
    ),
  );

  void say(String caption) => video.send(video.state.copyWith(caption: caption));
}

Finder byGlyph(MonoIconData icon) =>
    find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == icon, skipOffstage: false);
Finder get play => find.bySemanticsLabel('Play video');
Finder get pause => find.bySemanticsLabel('Pause video');
Finder get replay => find.bySemanticsLabel('Replay');
Finder get retry => find.bySemanticsLabel('Try again');
Finder get mute => find.bySemanticsLabel('Turn off sound');
Finder get unmute => find.bySemanticsLabel('Turn on sound');
Finder get captions => find.bySemanticsLabel('Captions');
Finder get full => find.bySemanticsLabel('Full screen');
Finder get exitFull => find.bySemanticsLabel('Exit full screen');

void main() {
  const pointer = Around(density: MonoDensity.pointer, size: Windows.desktop);
  final player = find.byType(MonoVideoPlayer);
  final timeline = find.byType(Scrubber);
  final center = find.byType(VideoCenterButton);
  final panel = find.descendant(of: find.byType(VideoCaptions), matching: find.byType(DecoratedBox));
  final picture = find.byWidgetPredicate((widget) => widget is ColoredBox && widget.key == const ValueKey('picture'));
  bool hasFocus(WidgetTester tester, Finder finder) =>
      tester.semanticsOf(finder).flagsCollection.isFocused.toBoolOrNull() ?? false;
  String valueOf(WidgetTester tester) => tester.semanticsOf(timeline).value;

  /// The controls show and take a press.
  bool shows(WidgetTester tester) {
    final gate = tester.widget<PointerGate>(find.ancestor(of: timeline, matching: find.byType(PointerGate)).first);
    final opacity = tester.widget<Opacity>(find.ancestor(of: timeline, matching: find.byType(Opacity)).first).opacity;
    expect(gate.isOpen, opacity > 0, reason: 'opacity $opacity');
    return gate.isOpen;
  }

  /// A place of the picture with no control on it.
  Offset free(WidgetTester tester) => tester.getTopLeft(player) + const Offset(24, 24);

  Future<void> tapPlay(WidgetTester tester) async {
    await tester.tap(play);
    await tester.next();
  }

  Future<TestGesture> mouseOn(WidgetTester tester, Offset place) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(place);
    await tester.pump();
    return mouse;
  }

  Future<void> click(WidgetTester tester, Offset place) async {
    final mouse = await tester.startGesture(place, kind: PointerDeviceKind.mouse);
    await mouse.up();
    await tester.next();
  }

  testWidgets('video-player/role: a group with the name of the video, and controls with a name and a state', (
    tester,
  ) async {
    final item = _Player();
    await tester.pumpMono(item(hasCaptions: true));
    expect(tester.semanticsOf(player).label, 'How we make a bag');
    expect(tester.semanticsOf(play), isSemantics(label: 'Play video', isButton: true, hasTapAction: true));
    expect(tester.semanticsOf(captions), isSemantics(isButton: true, hasToggledState: true, isToggled: false));
    expect(full, findsOneWidget);
    // The name tells the state of the sound.
    await tester.tap(mute);
    await tester.next();
    expect(mute, findsNothing);
    expect(unmute, findsOneWidget);
    await tester.tap(captions);
    await tester.next();
    expect(tester.semanticsOf(captions), isSemantics(isButton: true, hasToggledState: true, isToggled: true));
    await tapPlay(tester);
    expect(tester.semanticsOf(pause), isSemantics(label: 'Pause video', isButton: true));
  });

  testWidgets('video-player/no-autoplay: nothing starts with no press', (tester) async {
    final item = _Player(FakeVideo(null));
    await tester.pumpMono(item(initialCaptions: true, hasCaptions: true), settle: false);
    item.video.send(const MonoPlaybackState(duration: Duration(seconds: 9)));
    await tester.pumpAndSettle();
    expect(item.video.count('play'), 0);
    expect(item.events, isEmpty);
  });

  testWidgets('video-player/one-item: a video with sound stops the item before it, and this one keeps its time', (
    tester,
  ) async {
    final first = _Player(), second = _Player();
    await tester.pumpMono(
      Column(
        children: [
          first(label: 'First', width: 300),
          second(label: 'Second', width: 300),
        ],
      ),
    );
    await tester.tap(play.first);
    first.video.playTo(7);
    await tester.next();
    await tester.tap(play.last);
    await tester.next();
    expect(first.video.state.isPlaying, isFalse);
    expect(first.video.state.position, const Duration(seconds: 7));
    expect(first.events, ['play', 'pause']);
    expect(second.video.state.isPlaying, isTrue);
  });

  testWidgets('video-player/one-item: a video with no sound stops nothing, and it stops the other one with its sound', (
    tester,
  ) async {
    final first = _Player(), second = _Player();
    await tester.pumpMono(
      Column(
        children: [
          first(label: 'First', width: 300),
          second(label: 'Second', width: 300),
        ],
      ),
    );
    await tester.tap(mute.last);
    await tester.tap(play.first);
    await tester.next();
    await tester.tap(play.last);
    await tester.next();
    expect(first.video.state.isPlaying && second.video.state.isPlaying, isTrue);
    await tester.tap(unmute);
    await tester.next();
    expect(first.video.state.isPlaying, isFalse);
    expect(second.video.state.isPlaying, isTrue);
  });

  testWidgets('video-player/controls: they show before the play, during a pause, and with the focus of the keyboard', (
    tester,
  ) async {
    final item = _Player();
    await tester.pumpMono(item());
    expect(shows(tester), isTrue);
    await tapPlay(tester);
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(shows(tester), isFalse);
    item.video.pause();
    await tester.next();
    await tester.pumpAndSettle();
    expect(shows(tester), isTrue);
    await tapPlay(tester);
    await tester.pumpAndSettle(const Duration(seconds: 4));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(shows(tester), isTrue);
  });

  testWidgets('video-player/controls: the poster shows before the first play, also when it does not load', (
    tester,
  ) async {
    final item = _Player();
    await tester.pumpMono(item(poster: MemoryImage(Uint8List(0))));
    expect(find.byType(Image), findsOneWidget);
    await tapPlay(tester);
    item.video.playTo(1);
    await tester.next();
    expect(find.byType(Image), findsNothing);
    // It does not come back at the end or during a pause.
    item.video.end();
    await tester.next();
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('video-player/hide: the controls and the pointer go away after 3 seconds, and they take no press', (
    tester,
  ) async {
    final item = _Player();
    await tester.pumpMono(item(), around: pointer);
    final mouse = await mouseOn(tester, free(tester));
    await click(tester, free(tester));
    await tester.pump(const Duration(milliseconds: 2900));
    expect(shows(tester), isTrue);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(shows(tester), isFalse);
    MouseCursor cursor() =>
        tester.widget<MouseRegion>(find.descendant(of: player, matching: find.byType(MouseRegion)).first).cursor;
    expect(cursor(), SystemMouseCursors.none);
    await mouse.moveBy(const Offset(4, 0));
    await tester.pumpAndSettle();
    expect(shows(tester), isTrue);
    expect(cursor(), MouseCursor.defer);
    // The pointer leaves the player.
    await mouse.moveTo(tester.getBottomRight(player) + const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(shows(tester), isFalse);
  });

  testWidgets('video-player/hide: a press on a hidden control does nothing but show the controls', (tester) async {
    final item = _Player();
    await tester.pumpMono(item());
    final place = tester.getCenter(mute);
    await tapPlay(tester);
    await tester.pumpAndSettle(const Duration(seconds: 4));
    await tester.tapAt(place);
    await tester.pumpAndSettle();
    expect(item.video.count('muted'), 0);
    expect(shows(tester), isTrue);
  });

  testWidgets('video-player/hide: the controls stay for a screen reader', (tester) async {
    final item = _Player();
    await tester.pumpMono(
      Builder(
        builder: (context) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(accessibleNavigation: true), child: item()),
      ),
    );
    await tapPlay(tester);
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(shows(tester), isTrue);
  });

  testWidgets('video-player/press: a click plays and pauses', (tester) async {
    final item = _Player();
    await tester.pumpMono(item(), around: pointer);
    await click(tester, free(tester));
    expect(item.events, ['play']);
    // The center has no button for a mouse during the play.
    expect(center, findsNothing);
    await click(tester, free(tester));
    expect(item.events, ['play', 'pause']);
    expect(center, findsOneWidget);
  });

  testWidgets('video-player/press: a tap shows and removes the controls, and the center plays and pauses', (
    tester,
  ) async {
    final item = _Player();
    await tester.pumpMono(item());
    await tester.tap(center);
    await tester.next();
    expect(item.events, ['play']);
    expect(center, findsOneWidget);
    await tester.tapAt(free(tester));
    await tester.pumpAndSettle();
    expect(shows(tester), isFalse);
    expect(item.events, ['play']);
    await tester.tapAt(free(tester));
    await tester.pumpAndSettle();
    expect(shows(tester), isTrue);
    await tester.tap(center);
    await tester.next();
    expect(item.events, ['play', 'pause']);
  });

  testWidgets('video-player/keys: the keys operate the player with the focus only', (tester) async {
    final item = _Player();
    await tester.pumpMono(item(hasCaptions: true), around: pointer);
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.next();
    }

    await press(LogicalKeyboardKey.keyK);
    expect(item.events, isEmpty);
    await click(tester, free(tester));
    await press(LogicalKeyboardKey.keyK);
    expect(item.events, ['play', 'pause']);
    await press(LogicalKeyboardKey.space);
    expect(item.events.last, 'play');
    item.video.playTo(20);
    await tester.next();
    await press(LogicalKeyboardKey.arrowRight);
    await press(LogicalKeyboardKey.arrowRight);
    expect(item.video.state.position, const Duration(seconds: 30));
    await press(LogicalKeyboardKey.arrowLeft);
    expect(item.video.state.position, const Duration(seconds: 25));
    await press(LogicalKeyboardKey.keyM);
    expect(item.video.calls.last, 'muted true');
    await press(LogicalKeyboardKey.keyC);
    expect(item.events.last, 'captions true');
    await press(LogicalKeyboardKey.keyF);
    await tester.pumpAndSettle();
    expect(item.events.last, 'full true');
    await press(LogicalKeyboardKey.keyF);
    await tester.pumpAndSettle();
    expect(item.events.last, 'full false');
    // A shortcut of the app has a second key.
    item.events.clear();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await press(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(item.events, isEmpty);
  });

  testWidgets('video-player/keys: Space on a button presses the button', (tester) async {
    final item = _Player();
    await tester.pumpMono(item(), around: pointer);
    focusIn(tester, mute);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.next();
    expect(item.video.calls, ['muted true']);
    expect(item.events, isEmpty);
  });

  testWidgets('video-player/keys: the letters operate with a keyboard that has no Latin letters', (tester) async {
    final item = _Player();
    await tester.pumpMono(item(), around: pointer);
    await click(tester, free(tester));
    // ignore: deprecated_member_use, the test keyboard has only the keys of one alphabet.
    tester.binding.keyEventManager.keyMessageHandler!(
      // ignore: deprecated_member_use
      const KeyMessage([
        KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.keyK,
          logicalKey: LogicalKeyboardKey(0x43b),
          timeStamp: Duration.zero,
        ),
      ], null),
    );
    await tester.next();
    expect(item.events, ['play', 'pause']);
  });

  testWidgets('video-player/keys: a key that the user holds down plays one time', (tester) async {
    final item = _Player();
    await tester.pumpMono(item(), around: pointer);
    await click(tester, free(tester));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyK);
    await tester.next();
    expect(item.events, ['play', 'pause']);
  });

  testWidgets('video-player/timeline: a slider with the time and the length, from the left in each language', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      final item = _Player();
      await tester.pumpMono(item(), around: Around(direction: direction));
      item.video.send(item.video.state.copyWith(loaded: const Duration(seconds: 30)));
      item.video.playTo(14);
      await tester.next();
      expect(tester.semanticsOf(timeline).flagsCollection.isSlider, isTrue);
      expect(valueOf(tester), '0:14 of 0:45');
      final look = tester.widget<VideoTimeline>(find.byType(VideoTimeline));
      expect(look.played, closeTo(14 / 45, 0.001));
      expect(look.loaded, closeTo(30 / 45, 0.001));
      final rect = tester.getRect(find.byType(VideoTimeline));
      await tester.tapAt(Offset(rect.left + rect.width / 5, rect.center.dy));
      await tester.next();
      expect(item.video.state.position.inMilliseconds, closeTo(9000, 60));
    }
  });

  testWidgets('video-player/timeline: a drag shows the time, and the video goes there at the release', (tester) async {
    final item = _Player();
    await tester.pumpMono(item());
    final rect = tester.getRect(find.byType(VideoTimeline));
    final finger = await tester.startGesture(rect.centerLeft);
    await finger.moveBy(const Offset(30, 0));
    await finger.moveTo(rect.center);
    await tester.pump();
    expect(find.textContaining('0:22'), findsOneWidget);
    expect(item.video.count('seek'), 0);
    await finger.up();
    await tester.next();
    expect(item.video.count('seek'), 1);
    expect(item.video.state.position.inMilliseconds, closeTo(22500, 60));
  });

  testWidgets('video-player/timeline: Home, End, and the arrow keys', (tester) async {
    final item = _Player();
    await tester.pumpMono(item());
    item.video.playTo(20);
    focusIn(tester, timeline);
    await tester.next();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.next();
    expect(item.video.state.position, const Duration(seconds: 25));
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.next();
    expect(item.video.state.position, Duration.zero);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.next();
    expect(item.video.state.position, const Duration(seconds: 45));
    expect(replay, findsOneWidget);
  });

  testWidgets('video-player/captions: a dark panel above the controls, and at the bottom edge with no controls', (
    tester,
  ) async {
    final item = _Player();
    await tester.pumpMono(item(hasCaptions: true, initialCaptions: true, width: 640), around: pointer);
    expect(item.video.calls, ['captions true']);
    // A library can give the first text before the play.
    item.say('Each bag takes two days to make, and each handle is one piece of leather that we cut by hand.');
    await tester.next();
    expect(panel, findsNothing);
    await click(tester, free(tester));
    item.video.playTo(1);
    await tester.next();
    final rect = tester.getRect(player);
    expect(tester.getSize(panel).width, lessThanOrEqualTo(rect.width * 0.8));
    expect(tester.getRect(panel).bottom, lessThanOrEqualTo(tester.getRect(find.byType(VideoTimeline)).top));
    final style = tester.renderObject<RenderParagraph>(find.descendant(of: panel, matching: find.byType(RichText)));
    expect(style.text.style!.fontSize, 16);
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(tester.getRect(panel).bottom, rect.bottom - 8);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.next();
    expect(panel, findsNothing);
    expect(item.video.calls.last, 'captions false');
    expect(item.events.last, 'captions false');
  });

  testWidgets('video-player/captions: the control shows only for a video with captions, and nothing loads before', (
    tester,
  ) async {
    final item = _Player();
    await tester.pumpMono(item());
    expect(captions, findsNothing);
    await tester.pumpMono(item(hasCaptions: true));
    expect(captions, findsOneWidget);
    expect(item.video.calls, isEmpty);
  });

  testWidgets('video-player/captions: the first line shows for each length and each text size', (tester) async {
    for (final textSize in [1.0, 2.0, 3.0]) {
      final item = _Player();
      await tester.pumpMono(
        item(label: '$textSize', hasCaptions: true, initialCaptions: true, width: 288),
        around: Around(textSize: textSize),
      );
      item
        ..video.playTo(1)
        ..say('We cut the handles from one piece of leather.\n' * 5);
      await tester.next();
      expect(tester.getRect(panel).top, greaterThanOrEqualTo(tester.getRect(player).top), reason: '$textSize');
    }
  });

  testWidgets('video-player/captions: the text has its own language', (tester) async {
    final item = _Player();
    await tester.pumpMono(item(hasCaptions: true, initialCaptions: true, captionsLocale: const Locale('fr')));
    item
      ..video.playTo(1)
      ..say('Bonjour');
    await tester.next();
    final text = find.descendant(of: panel, matching: find.byType(RichText));
    expect(tester.widget<RichText>(text).locale, const Locale('fr'));
  });

  testWidgets('video-player/captions-size: the text follows the user and stops at a maximum of the width', (
    tester,
  ) async {
    for (final (width, textSize, expected, line) in [
      (358.0, 1.0, 16.0, 22.0),
      (358.0, 1.2, 19.2, 26.4),
      (358.0, 2.0, 20.0, 28.0),
      (480.0, 3.0, 20.0, 28.0),
      (720.0, 3.0, 30.0, 42.0),
    ]) {
      final item = _Player();
      await tester.pumpMono(
        item(label: '$width $textSize', hasCaptions: true, initialCaptions: true, width: width),
        around: Around(textSize: textSize, size: Windows.desktop),
      );
      item
        ..video.playTo(1)
        ..say('The loom is ready.');
      await tester.next();
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: panel, matching: find.byType(RichText)),
      );
      expect(paragraph.textScaler, TextScaler.noScaling);
      expect(paragraph.text.style!.fontSize, closeTo(expected, 0.01), reason: '$width $textSize');
      expect(paragraph.size.height, closeTo(line, 1), reason: '$width $textSize');
    }
  });

  testWidgets('video-player/captions-size: two lines have space above the controls at each width', (tester) async {
    for (final width in [288.0, 358.0, 375.0, 480.0, 640.0]) {
      for (final textSize in [1.0, 2.0, 3.0]) {
        final item = _Player();
        await tester.pumpMono(
          item(label: '$width $textSize', hasCaptions: true, initialCaptions: true, width: width),
          around: Around(textSize: textSize, size: Windows.desktop),
        );
        item
          ..video.playTo(1)
          ..say(width < 375 ? 'The loom is ready.' : 'The loom is ready.\nEach bag takes two days.');
        await tester.next();
        expect(
          tester.getRect(panel).bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(VideoTimeline)).top),
          reason: '$width $textSize',
        );
        expect(tester.getRect(panel).top, greaterThanOrEqualTo(tester.getRect(player).top), reason: '$width $textSize');
        if (width < 480) expect(center, findsNothing);
      }
    }
  });

  testWidgets('video-player/full-screen: the same player on the full window, and Escape closes it', (tester) async {
    final item = _Player();
    await tester.pumpMono(item(hasCaptions: true, initialCaptions: true), around: pointer);
    await click(tester, free(tester));
    item
      ..video.playTo(9)
      ..say('The loom is ready.');
    await tester.next();
    await tester.tap(full);
    await tester.pumpAndSettle();
    expect(tester.getSize(timeline).width, greaterThan(1000));
    expect(picture, findsOneWidget);
    expect(find.text('The loom is ready.'), findsOneWidget);
    expect(exitFull, findsOneWidget);
    // The video plays on, and nothing starts again.
    expect(item.events, ['play', 'full true']);
    expect(item.video.count('play'), 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(item.events, ['play', 'full true', 'full false']);
    expect(full, findsOneWidget);
    expect(picture, findsOneWidget);
    expect(item.video.state.isPlaying, isTrue);
    expect(valueOf(tester), '0:09 of 0:45');
  });

  testWidgets('video-player/full-screen: the control with the focus keeps it on the way there and back', (
    tester,
  ) async {
    final item = _Player();
    await tester.pumpMono(item(), around: pointer);
    focusIn(tester, full);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(hasFocus(tester, exitFull), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(hasFocus(tester, full), isTrue);
  });

  testWidgets('video-player/full-screen: a new video, new captions, and an app that removes the player', (
    tester,
  ) async {
    final item = _Player(), other = _Player(FakeVideo(20));
    await tester.pumpMono(item());
    await tester.tap(full);
    await tester.pumpAndSettle();
    await tester.pumpMono(item(playback: other.video, hasCaptions: true));
    await tester.pumpAndSettle();
    expect(valueOf(tester), '0:00 of 0:20');
    expect(captions, findsOneWidget);
    await tester.pumpMono(const SizedBox());
    await tester.pumpAndSettle();
    expect(timeline, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('video-player/full-screen: a phone hides the bars of the system and shows them again', (tester) async {
    final modes = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setEnabledSystemUIMode') modes.add(call.arguments);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(_Player()());
    await tester.tap(full);
    await tester.pumpAndSettle();
    expect(modes, ['SystemUiMode.immersiveSticky']);
    await tester.tap(exitFull);
    await tester.pumpAndSettle();
    expect(modes, ['SystemUiMode.immersiveSticky', 'SystemUiMode.edgeToEdge']);
  });

  testWidgets('video-player/full-screen: the picture in picture shows only for an app that has it, in a wide player', (
    tester,
  ) async {
    var floats = 0;
    final item = _Player();
    final float = find.bySemanticsLabel('Picture in picture');
    await tester.pumpMono(item(width: 640), around: pointer);
    expect(float, findsNothing);
    await tester.pumpMono(item(width: 640, onFloat: () => floats++), around: pointer);
    await tester.tap(float);
    expect(floats, 1);
    await tester.pumpMono(item(width: 400, onFloat: () => floats++), around: pointer);
    expect(float, findsNothing);
  });

  testWidgets('video-player/waiting: the picture stays, the spinner shows, and a pause stops the wait', (tester) async {
    final item = _Player();
    await tester.pumpMono(item());
    await tapPlay(tester);
    item.video.playTo(5);
    item.video.send(item.video.state.copyWith(isWaiting: true));
    await tester.next();
    expect(picture, findsOneWidget);
    expect(find.byType(Spinner), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    await tester.tap(pause);
    await tester.next();
    expect(find.byType(Spinner), findsNothing);
    expect(item.events, ['play', 'pause']);
  });

  testWidgets('video-player/waiting: a press before the video is there plays it when it comes', (tester) async {
    final item = _Player();
    await tester.pumpMono(item(hasSource: false, duration: const Duration(seconds: 45)));
    expect(valueOf(tester), '0:00 of 0:45');
    await tapPlay(tester);
    expect(find.byType(Spinner), findsOneWidget);
    expect(item.events, isEmpty);
    await tester.pumpMono(item(), settle: false);
    await tester.next();
    expect(item.video.count('play'), 1);
    expect(item.events, ['play']);
    expect(find.byType(Spinner), findsNothing);
  });

  testWidgets('video-player/ended: Replay starts from the start, also after a move to the end', (tester) async {
    final item = _Player();
    await tester.pumpMono(item());
    await tapPlay(tester);
    item.video.end();
    await tester.next();
    expect(item.events, ['play', 'ended']);
    expect(replay, findsOneWidget);
    expect(find.byType(VideoReplay), findsOneWidget);
    expect(center, findsNothing);
    expect(picture, findsOneWidget);
    await tester.tap(find.byType(VideoReplay));
    await tester.next();
    expect(item.video.state.position, Duration.zero);
    expect(item.video.state.isPlaying, isTrue);
    expect(pause, findsOneWidget);
    final rect = tester.getRect(find.byType(VideoTimeline));
    await tester.dragFrom(rect.center, Offset(rect.width, 0));
    await tester.next();
    expect(replay, findsOneWidget);
    expect(find.byType(VideoReplay), findsOneWidget);
  });

  testWidgets('video-player/failed: the problem one time, and Try again goes to the last time', (tester) async {
    final messages = listen(tester);
    final item = _Player();
    await tester.pumpMono(item());
    focusIn(tester, play);
    await tapPlay(tester);
    item.video.playTo(20);
    await tester.next();
    item.video.fail();
    await tester.next();
    item.video.send(item.video.state.copyWith(isPlaying: false));
    await tester.next();
    await tester.pumpAndSettle();
    expect(find.text('Cannot play this video'), findsOneWidget);
    expect(messages.where((message) => message == 'Cannot play this video'), hasLength(1));
    // The app gets the failure only, and no pause.
    expect(item.events, ['play', 'error']);
    expect(timeline, findsNothing);
    // The focus was at the button for the play.
    expect(hasFocus(tester, retry), isTrue);
    await tester.tap(retry);
    await tester.next();
    await tester.pumpAndSettle();
    expect(item.video.count('load'), 1);
    expect(item.video.state.position, const Duration(seconds: 20));
    expect(item.video.state.isPlaying, isTrue);
    expect(hasFocus(tester, pause), isTrue);
  });

  testWidgets('video-player/failed: a failure takes no focus from a different control', (tester) async {
    final item = _Player();
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(
      Column(
        children: [
          item(),
          MonoButton(onPressed: () {}, focusNode: node, child: const Text('Other')),
        ],
      ),
    );
    node.requestFocus();
    await tester.pump();
    item.video.fail();
    await tester.next();
    await tester.pumpAndSettle();
    expect(node.hasPrimaryFocus, isTrue);
  });

  testWidgets('video-player/failed: a new video after a failure starts at its beginning', (tester) async {
    final item = _Player(), other = _Player();
    await tester.pumpMono(item());
    await tapPlay(tester);
    item.video.playTo(20);
    await tester.next();
    item.video.fail();
    await tester.next();
    item.video.loads = Completer();
    await tester.tap(retry);
    await tester.next();
    await tester.pumpMono(item(playback: other.video), settle: false);
    item.video.loads!.complete();
    await tester.next();
    await tester.pumpAndSettle();
    expect(valueOf(tester), '0:00 of 0:45');
    expect(other.video.calls, isEmpty);
    expect(play, findsOneWidget);
  });

  testWidgets('video-player/failed: a failure during a drag ends the drag', (tester) async {
    final item = _Player();
    await tester.pumpMono(item());
    await tapPlay(tester);
    final rect = tester.getRect(find.byType(VideoTimeline));
    final finger = await tester.startGesture(rect.centerLeft);
    await finger.moveBy(const Offset(30, 0));
    await finger.moveTo(rect.center);
    await tester.pump();
    item.video.fail();
    await tester.next();
    await finger.up();
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.next();
    item.video.playTo(3);
    await tester.next();
    expect(valueOf(tester), '0:03 of 0:45');
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('video-player/size: the ratio is the same in each state and for each video', (tester) async {
    for (final ratio in [null, 9 / 16, 4 / 3, 21 / 9]) {
      final item = _Player(FakeVideo(45, ratio));
      await tester.pumpMono(item(label: '$ratio', width: 320));
      void same() => expect(tester.getSize(player).height, closeTo(180, 0.01));
      same();
      final rect = tester.getRect(picture);
      expect(rect.width / rect.height, closeTo(ratio ?? 16 / 9, 0.01));
      expect(tester.getRect(player).expandToInclude(rect), tester.getRect(player));
      await tapPlay(tester);
      same();
      item.video.end();
      await tester.next();
      same();
      item.video.fail();
      await tester.next();
      same();
    }
  });

  testWidgets('video-player/size: the controls are 44 px for touch and 36 px for a pointer', (tester) async {
    await tester.pumpMono(_Player()());
    expect(
      tester.getSize(find.ancestor(of: byGlyph(MonoIcons.volume), matching: find.byType(PressScale)).first),
      const Size(44, 44),
    );
    await tester.pumpMono(_Player()(), around: pointer);
    expect(
      tester.getSize(find.ancestor(of: byGlyph(MonoIcons.volume), matching: find.byType(PressScale)).first),
      const Size(36, 36),
    );
  });

  testWidgets('video-player/size: the center is above the controls of a small player', (tester) async {
    for (final textSize in [1.0, 2.0]) {
      final item = _Player(FakeVideo(5400));
      await tester.pumpMono(
        item(label: '$textSize', width: 288),
        around: Around(textSize: textSize),
      );
      final button = tester.getRect(center);
      expect(button.bottom, lessThanOrEqualTo(tester.getRect(find.byType(VideoTimeline)).top + 0.01));
      expect(button.top, greaterThanOrEqualTo(tester.getRect(player).top));
    }
  });

  for (final options in [false, true]) {
    testWidgets(
      'video-player/size: the time and the length show in a small player${options ? ', with the text options' : ''}',
      (tester) async {
        if (options) tester.useTextOptions();
        for (final width in [288.0, 358.0]) {
          for (final textSize in [1.0, 1.3, 2.0, 3.0]) {
            final item = _Player(FakeVideo(5400));
            await tester.pumpMono(
              item(label: '$width $textSize', width: width, hasCaptions: true),
              around: Around(textSize: textSize),
            );
            item.video.playTo(3700);
            await tester.next();
            final text = find.textContaining('1:01:40');
            expect(tester.takeException(), isNull);
            expect(tester.widget<Text>(text).data, contains('1:30:00'));
            final rect = tester.getRect(text);
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(of: text, matching: find.byType(RichText)),
            );
            // Nothing cuts the text.
            expect(
              paragraph.getMaxIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(tester.getSize(text).width + 0.5),
              reason: '$width $textSize',
            );
            expect(tester.getRect(player).expandToInclude(rect), tester.getRect(player), reason: '$width $textSize');
            expect(rect.overlaps(tester.getRect(mute)), isFalse, reason: '$width $textSize');
          }
        }
      },
    );
  }

  // n/a video-player/forced-colors: the platforms of Flutter have no forced colors.

  testWidgets('video-player/motion: the controls fade, and an icon grows from 0.8', (tester) async {
    final item = _Player();
    await tester.pumpMono(item());
    await tapPlay(tester);
    await tester.pump(const Duration(milliseconds: 30));
    final icon = find.descendant(of: pause, matching: byGlyph(MonoIcons.pause));
    final scale = tester
        .widget<Transform>(find.ancestor(of: icon, matching: find.byType(Transform)).first)
        .transform
        .storage[0];
    expect(scale, inExclusiveRange(0.8, 1));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 3000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final opacity = tester.widget<Opacity>(find.ancestor(of: timeline, matching: find.byType(Opacity)).first);
    expect(opacity.opacity, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
  });

  testWidgets('video-player/motion: with reduced motion, the controls do not fade and no button scales', (
    tester,
  ) async {
    final item = _Player();
    await tester.pumpMono(item(), around: const Around(reducedMotion: true));
    await tapPlay(tester);
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(tester.getCenter(mute));
    await tester.pump(const Duration(milliseconds: 300));
    for (final transform in tester.widgetList<Transform>(
      find.descendant(of: find.byType(PressScale), matching: find.byType(Transform)),
    )) {
      expect(transform.transform.storage[0], 1);
    }
    await finger.up();
    await tester.pump(const Duration(milliseconds: 3000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(shows(tester), isFalse);
  });

  testWidgets('video-player/moment: the actions emit press, and the sound and the captions emit toggle', (
    tester,
  ) async {
    final moments = <MonoMomentEvent>[];
    final item = _Player();
    await tester.pumpMono(item(hasCaptions: true), moments: moments);
    Future<void> press(Finder control) async {
      await tester.tap(control);
      await tester.next();
    }

    await press(play);
    await press(pause);
    await press(mute);
    await press(unmute);
    await press(captions);
    await press(center);
    expect(
      [for (final event in moments) (event.moment, event.variant, event.source)],
      [
        (MonoMoment.press, null, 'video-player'),
        (MonoMoment.press, null, 'video-player'),
        (MonoMoment.toggle, 'off', 'video-player'),
        (MonoMoment.toggle, 'on', 'video-player'),
        (MonoMoment.toggle, 'on', 'video-player'),
        (MonoMoment.press, null, 'video-player'),
      ],
    );
  });

  testWidgets('a video that plays in a list continues out of view, and one that goes away stops', (tester) async {
    final item = _Player();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget list({bool has = true}) => ListView(
      controller: scroll,
      children: [if (has) item(), for (var i = 0; i < 40; i++) const SizedBox(height: 200)],
    );
    await tester.pumpMono(list(), alignment: null);
    await tapPlay(tester);
    scroll.jumpTo(5000);
    await tester.pumpAndSettle();
    expect(item.video.state.isPlaying, isTrue);
    await tester.pumpMono(list(has: false), alignment: null);
    expect(item.video.state.isPlaying, isFalse);
  });

  Widget openPage(BuildContext context) => _shared!(hasCaptions: true, label: 'Video');
  Future<void> open(WidgetTester tester) async {
    await tester.tap(full);
    await tester.next();
  }

  group('full screen', () {
    setUp(() => _shared = _Player());
    backTests('video-player', page: openPage, open: open, surface: () => exitFull);
    changeTests('video-player', page: openPage, open: open, content: () => find.byType(VideoView));
  });

  const long = 'We cut the handles from one piece of leather.\nThen we sew them by hand.';
  Widget sample(void Function(_Player item) change) => Builder(
    builder: (context) {
      final item = _Player(FakeVideo(5400));
      item.video.playTo(3700);
      change(item);
      return item(hasCaptions: true, initialCaptions: true, onFloat: () {});
    },
  );
  final samples = <String, WidgetBuilder>{
    'captions': (_) => sample((item) => item.say(long)),
    'ended': (_) => sample((item) => item.video.end()),
    'failed': (_) => sample((item) => item.video.fail()),
  };
  sizeTests('video-player', samples);
  targetTests('video-player', samples);
  contrastTests('video-player', samples);
}

_Player? _shared;

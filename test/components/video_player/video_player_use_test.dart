import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/scrubber.dart';
import 'package:monorithm_ui/src/components/video_player/video_captions.dart';
import 'package:monorithm_ui/src/components/video_player/video_center.dart';
import 'package:monorithm_ui/src/components/video_player/video_timeline.dart';
import 'package:monorithm_ui/src/base/pointer_gate.dart';
import 'package:monorithm_ui/src/components/video_player/video_view.dart';

import '../../base/fake_playback.dart';
import '../../common/common_tests.dart';

extension on WidgetTester {
  Future<void> next() async {
    await idle();
    await pump();
  }
}

Finder named(String name) => find.bySemanticsLabel(name);
final player = find.byType(MonoVideoPlayer);
final view = find.byType(VideoView);
final timeline = find.byType(Scrubber);
final panel = find.descendant(
  of: find.byType(VideoCaptions),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).borderRadius != null,
  ),
);

FakeVideo video([int? seconds = 45, double? ratio = 16 / 9]) {
  final video = FakeVideo(seconds, ratio);
  addTearDown(() {
    if (!video.isDisposed) video.dispose();
  });
  return video;
}

bool shows(WidgetTester tester) =>
    tester.widget<PointerGate>(find.ancestor(of: timeline, matching: find.byType(PointerGate)).first).isOpen;

void main() {
  const pointer = Around(density: MonoDensity.pointer, size: Windows.desktop);

  testWidgets('video-player/full-screen: a video that fails on the full screen has a control that closes it', (
    tester,
  ) async {
    final item = video();
    await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: item));
    await tester.tap(named('Full screen'));
    await tester.pumpAndSettle();
    await tester.tap(named('Play video'));
    await tester.next();
    item.fail();
    await tester.pumpAndSettle();
    expect(named('Try again'), findsOneWidget);
    expect(named('Exit full screen'), findsOneWidget);
  });

  testWidgets('video-player/role: a screen reader of a computer finds the controls during the play', (tester) async {
    final item = video();
    await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: item));
    await tester.tap(named('Play video'));
    await tester.next();
    await tester.pumpAndSettle(const Duration(seconds: 4));
    // The engines of macOS, Windows, and Linux never set accessibleNavigation, also with a screen reader.
    final actions = <String>[];
    void visit(SemanticsNode node) {
      if (node.getSemanticsData().hasAction(SemanticsAction.tap)) actions.add(node.label);
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester.nodeOf(player));
    expect(actions, isNotEmpty);
  });

  testWidgets('video-player/full-screen: the app gets onFullScreenChanged(false) when the player goes away in it', (
    tester,
  ) async {
    final item = video();
    final changes = <bool>[];
    await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: item, onFullScreenChanged: changes.add));
    await tester.tap(named('Full screen'));
    await tester.pumpAndSettle();
    await tester.pumpMono(const SizedBox());
    await tester.pumpAndSettle();
    expect(view, findsNothing);
    expect(changes, [true, false]);
  });

  testWidgets('video-player/role: the control of the sound tells the state of a video that comes back in a list', (
    tester,
  ) async {
    final item = video();
    var isMuted = false;
    final sound = _MutedVideo((value) => isMuted = value);
    addTearDown(sound.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(
      ListView(
        controller: scroll,
        children: [
          MonoVideoPlayer(label: 'Bag', playback: sound),
          for (var i = 0; i < 40; i++) const SizedBox(height: 200),
        ],
      ),
      alignment: null,
    );
    await tester.tap(named('Turn off sound'));
    await tester.next();
    expect(isMuted, isTrue);
    scroll.jumpTo(5000);
    await tester.pumpAndSettle();
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(named('Turn on sound'), isMuted ? findsOneWidget : findsNothing);
    item.pause();
  });

  for (final ratio in [0 / 0, 0.0, double.infinity]) {
    testWidgets('video-player/size: a library that gives the ratio $ratio before the load gives no error', (
      tester,
    ) async {
      await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: video(null, ratio)), settle: false);
      expect(tester.takeException(), isNull);
      await tester.pumpMono(const SizedBox());
    });
  }

  for (final (width, textSize) in [(320.0, 1.0), (320.0, 1.3), (320.0, 2.0), (358.0, 2.0), (640.0, 3.0)]) {
    testWidgets('video-player/size: a live video of one hour shows its full time, $width px, text $textSize', (
      tester,
    ) async {
      final item = video(null)..send(const MonoPlaybackState(position: Duration(hours: 1, minutes: 2, seconds: 3)));
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: MonoVideoPlayer(label: 'Bag', playback: item, hasCaptions: true),
        ),
        around: Around(textSize: textSize, size: const Size(800, 800)),
      );
      final text = find.byWidgetPredicate((widget) => widget is Text && (widget.data ?? '').contains('1:02:03'));
      final box = tester.renderObject<RenderBox>(text);
      final paragraph = tester.renderObject<RenderBox>(find.descendant(of: text, matching: find.byType(RichText)));
      expect(tester.takeException(), isNull);
      expect(box.size.width, greaterThanOrEqualTo(paragraph.getMaxIntrinsicWidth(double.infinity) - 0.5));
    });
  }

  for (final width in [288.0, 358.0, 390.0, 480.0, 520.0, 640.0]) {
    /// A player that plays a caption of two lines.
    Future<FakeVideo> speak(WidgetTester tester, {double textSize = 1, bool isWaiting = false}) async {
      final item = video();
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: MonoVideoPlayer(
            key: UniqueKey(),
            label: 'Bag',
            playback: item,
            hasCaptions: true,
            initialCaptions: true,
          ),
        ),
        around: Around(size: Windows.tablet, textSize: textSize),
      );
      await tester.tap(named('Play video'));
      const text = 'We cut the handles from one piece. Then we sew them by hand, and it takes two days.';
      item.send(item.state.copyWith(caption: text, isWaiting: isWaiting));
      await tester.next();
      return item;
    }

    testWidgets('video-player/ended: Replay does not cover the last caption, $width px', (tester) async {
      for (final textSize in [1.0, 2.0]) {
        final item = await speak(tester, textSize: textSize);
        item.end();
        await tester.pumpAndSettle();
        final replay = tester.getRect(find.byType(VideoReplay));
        expect(tester.getRect(player).expandToInclude(replay), tester.getRect(player));
        expect(
          panel.evaluate().isEmpty || !tester.getRect(panel).overlaps(replay),
          isTrue,
          reason: '$textSize: $replay',
        );
      }
    });

    testWidgets('video-player/waiting: the spinner does not cover the caption, $width px', (tester) async {
      for (final textSize in [1.0, 2.0]) {
        await speak(tester, textSize: textSize, isWaiting: true);
        // With the controls, and then with no controls.
        for (final seconds in [1, 4]) {
          await tester.pump(Duration(seconds: seconds));
          await tester.pump(const Duration(seconds: 1));
          final spinner = tester.getRect(find.byType(MediaCircle));
          expect(shows(tester), seconds == 1);
          expect(tester.getRect(player).expandToInclude(spinner), tester.getRect(player));
          expect(spinner.height, greaterThanOrEqualTo(32));
          expect(tester.getRect(panel).overlaps(spinner), isFalse, reason: '$textSize, $seconds s: $spinner');
          // Only a very small player has no place for the two.
          if (width >= 480) expect(tester.getRect(player).overlaps(tester.getRect(panel)), isTrue);
        }
        await tester.pumpMono(const SizedBox(), settle: false);
      }
    });

    testWidgets('video-player/captions: the button at the center does not cover the caption, $width px', (
      tester,
    ) async {
      for (final textSize in [1.0, 2.0]) {
        await speak(tester, textSize: textSize);
        final button = find.byType(VideoCenterButton);
        expect(tester.getRect(player).overlaps(tester.getRect(panel)), isTrue);
        expect(
          button.evaluate().isEmpty || !tester.getRect(panel).overlaps(tester.getRect(button)),
          isTrue,
          reason: '$textSize',
        );
      }
    });
  }

  for (final (width, density) in [
    (479.0, MonoDensity.pointer),
    (480.0, MonoDensity.pointer),
    (520.0, MonoDensity.touch),
  ]) {
    testWidgets('video-player/captions: a caption of one line and the button at the center, $width px', (tester) async {
      final item = video();
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: MonoVideoPlayer(label: 'Bag', playback: item, hasCaptions: true, initialCaptions: true),
        ),
        around: Around(size: Windows.tablet, density: density),
      );
      item
        ..playTo(1)
        ..send(item.state.copyWith(caption: 'We cut the handles.'));
      await tester.next();
      final button = find.byType(VideoCenterButton);
      // Only a small player shows no button here.
      expect(button, width < 480 ? findsNothing : findsOneWidget);
      if (width < 480) return;
      expect(tester.getCenter(button), tester.getCenter(player));
      expect(tester.getRect(panel).overlaps(tester.getRect(button)), isFalse);
    });
  }

  testWidgets('a player in a place that asks for its usual width gives no error', (tester) async {
    await tester.pumpMono(
      IntrinsicWidth(
        child: SizedBox(
          height: 180,
          child: MonoVideoPlayer(label: 'Bag', playback: video()),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a player in a sheet opens the full screen, and Escape closes only the full screen', (tester) async {
    final item = video();
    await tester.pumpMono(
      Builder(
        builder: (context) => MonoButton(
          onPressed: () => showMonoSheet<void>(
            context: context,
            title: 'Video',
            builder: (_) => MonoVideoPlayer(label: 'Bag', playback: item),
          ),
          child: const Text('Open'),
        ),
      ),
      around: pointer,
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(named('Full screen'));
    await tester.pumpAndSettle();
    expect(tester.getSize(view).width, greaterThan(1000));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(named('Full screen'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(player, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('video-player/keys: the keys operate after a key goes to a text field of the page', (tester) async {
    final item = video();
    final text = TextEditingController();
    addTearDown(text.dispose);
    await tester.pumpMono(
      Column(
        children: [
          MonoTextField(label: 'Message', controller: text),
          MonoVideoPlayer(label: 'Bag', playback: item),
        ],
      ),
      around: pointer,
    );
    await tester.tap(find.byType(EditableText), kind: PointerDeviceKind.mouse);
    await tester.pump();
    for (final key in [LogicalKeyboardKey.space, LogicalKeyboardKey.keyM, LogicalKeyboardKey.keyF]) {
      await tester.sendKeyEvent(key);
    }
    await tester.next();
    expect(item.calls, isEmpty);
    expect(named('Exit full screen'), findsNothing);
  });

  testWidgets('video-player/keys: a finger on the picture keeps the focus of a text field, and its keyboard', (
    tester,
  ) async {
    final item = video();
    await tester.pumpMono(
      Column(
        children: [
          MonoVideoPlayer(label: 'Bag', playback: item),
          const MonoTextField(label: 'Comment'),
        ],
      ),
    );
    await tester.tap(find.byType(EditableText));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    // The button at the center, and then a place of the picture with no control.
    for (final place in [
      tester.getCenter(find.byType(VideoCenterButton)),
      tester.getTopLeft(player) + const Offset(30, 30),
    ]) {
      await tester.tapAt(place);
      await tester.next();
      expect(item.state.isPlaying, isTrue);
      expect(tester.testTextInput.isVisible, isTrue, reason: '$place');
    }
    await tester.enterText(find.byType(EditableText), 'Beautiful');
    // A mouse gives the focus to the player.
    await tester.tapAt(tester.getTopLeft(player) + const Offset(30, 30), kind: PointerDeviceKind.mouse);
    await tester.next();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.text('Beautiful'), findsOneWidget);
  });

  testWidgets('video-player/keys: the keys operate after a press on the picture with a finger', (tester) async {
    final item = video();
    await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: item));
    await tester.tapAt(tester.getTopLeft(player) + const Offset(30, 30));
    await tester.next();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.next();
    expect(item.state.isPlaying, isTrue);
  });

  testWidgets('video-player/full-screen: a turn of the phone keeps the video, and Back goes to the page', (
    tester,
  ) async {
    final item = video(45, 9 / 16);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget page() => ListView(
      controller: scroll,
      children: [
        for (var i = 0; i < 6; i++) const SizedBox(height: 200),
        MonoVideoPlayer(label: 'Bag', playback: item),
        for (var i = 0; i < 6; i++) const SizedBox(height: 200),
      ],
    );
    await tester.pumpMono(page(), alignment: null);
    scroll.jumpTo(700);
    await tester.pumpAndSettle();
    await tester.tap(named('Play video'));
    await tester.next();
    await tester.tap(named('Full screen'));
    await tester.pumpAndSettle();
    await tester.pumpMono(
      page(),
      alignment: null,
      around: const Around(size: Size(844, 390), padding: EdgeInsets.only(left: 47, right: 47, bottom: 21)),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(view), const Rect.fromLTWH(0, 0, 844, 390));
    expect(tester.getRect(timeline).left, greaterThanOrEqualTo(47));
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(item.count('pause'), 0);
    expect(item.count('play'), 1);
    expect(item.count('seek'), 0);
    expect(find.byType(VideoView, skipOffstage: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('video-player/captions: the poster of a new video that has a time does not cover its picture', (
    tester,
  ) async {
    final second = video()..playTo(12);
    const poster = AssetImage('none');
    await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: video(), poster: poster));
    await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: second, poster: poster));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('video-player/full-screen: after the full screen, a phone gets back the bars that the app had', (
    tester,
  ) async {
    final modes = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method.contains('SystemUI') || call.method.contains('Overlays')) {
        modes.add('${call.method} ${call.arguments}');
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final item = video();
    await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: item));
    await tester.tap(named('Full screen'));
    await tester.pumpAndSettle();
    await tester.pumpMono(const SizedBox());
    await tester.pumpAndSettle();
    printOnFailure('$modes');
    expect(modes.last, contains('edgeToEdge'));
  });

  testWidgets('a wrapper for a library plays, waits, ends, starts again, and repairs a failure', (tester) async {
    final library = _Library();
    final item = _LibraryVideo(library);
    addTearDown(item.dispose);
    final events = <String>[];
    await tester.pumpMono(
      MonoVideoPlayer(
        label: 'Bag',
        playback: item,
        onPlay: () => events.add('play'),
        onPause: () => events.add('pause'),
        onEnded: () => events.add('ended'),
        onError: () => events.add('error'),
      ),
      settle: false,
    );
    expect(tester.takeException(), isNull, reason: 'before the load');
    await library.open();
    await tester.next();
    await tester.tap(named('Play video'));
    await tester.next();
    expect(events, ['play']);
    library.at(45000, completed: true);
    await tester.next();
    await tester.pumpAndSettle();
    expect(events, ['play', 'ended']);
    await tester.tap(named('Replay'));
    await tester.next();
    await tester.next();
    expect(library.position, Duration.zero);
    expect(events, ['play', 'ended', 'play']);
    library.at(20000);
    await tester.next();
    library.error();
    await tester.next();
    expect(events.last, 'error');
    await tester.tap(named('Try again'));
    await tester.next();
    await tester.next();
    expect(library.position, const Duration(seconds: 20));
    expect(library.playing, isTrue);
    await tester.pumpMono(const SizedBox());
  });

  testWidgets('video-player/full-screen: a page with a different layout in landscape keeps the full screen', (
    tester,
  ) async {
    final item = video();
    Widget page() => Builder(
      builder: (context) {
        final play = MonoVideoPlayer(label: 'Bag', playback: item);
        return MediaQuery.sizeOf(context).width < 768
            ? Column(children: [play, const Text('Details')])
            : Row(
                children: [
                  Expanded(child: play),
                  const Text('Details'),
                ],
              );
      },
    );
    await tester.pumpMono(page());
    await tester.tap(named('Play video'));
    await tester.next();
    await tester.tap(named('Full screen'));
    await tester.pumpAndSettle();
    await tester.pumpMono(page(), around: const Around(size: Size(844, 390)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(named('Exit full screen'), findsOneWidget);
    expect(item.state.isPlaying, isTrue);
  });

  testWidgets('video-player/full-screen: a new layout keeps the full screen, and the app gets no event', (
    tester,
  ) async {
    final item = video();
    final events = <String>[];
    Widget page({required bool isWide, bool measures = false}) {
      final play = MonoVideoPlayer(
        label: 'Bag',
        playback: item,
        onFullScreenChanged: (isFull) => events.add('full $isFull'),
        onPlay: () => events.add('play'),
        onPause: () => events.add('pause'),
      );
      Widget layout(bool isWide) => isWide ? Row(children: [Expanded(child: play)]) : Column(children: [play]);
      return measures
          ? LayoutBuilder(builder: (context, constraints) => layout(constraints.maxWidth > 768))
          : layout(isWide);
    }

    // A page that builds again while the full screen is open.
    await tester.pumpMono(page(isWide: false));
    await tester.tap(named('Turn off sound'));
    await tester.tap(named('Play video'));
    await tester.next();
    await tester.tap(named('Full screen'));
    await tester.pumpAndSettle();
    final state = tester.state(view);
    await tester.pumpMono(page(isWide: true), around: const Around(size: Windows.landscape));
    await tester.pumpAndSettle();
    expect(events, ['play', 'full true']);
    expect(tester.state(view), same(state), reason: 'The picture and the controls stay');
    await tester.tap(named('Exit full screen'));
    await tester.pumpAndSettle();
    expect(events, ['play', 'full true', 'full false']);
    expect(item.state.isPlaying, isTrue);
    expect(find.descendant(of: player, matching: view), findsOneWidget);
    expect(named('Turn on sound'), findsOneWidget);
    await tester.pumpMono(const SizedBox());
    await tester.pumpAndSettle();
    expect(item.state.isPlaying, isFalse);

    // A page that measures its place gets its new layout only when the full screen closes.
    events.clear();
    await tester.pumpMono(page(isWide: false, measures: true));
    await tester.tap(named('Play video'));
    await tester.next();
    await tester.tap(named('Full screen'));
    await tester.pumpAndSettle();
    await tester.pumpMono(page(isWide: false, measures: true), around: const Around(size: Windows.landscape));
    await tester.pumpAndSettle();
    await tester.tap(named('Exit full screen'));
    await tester.pumpAndSettle();
    expect(find.byType(Row), findsWidgets);
    expect(item.state.isPlaying, isTrue);
    expect(events, ['play', 'full true', 'full false']);
    expect(find.descendant(of: player, matching: view), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('video-player/full-screen: a second player with the same video does not take the full screen', (
    tester,
  ) async {
    final item = video();
    Widget page(int count) => Column(
      children: [
        for (var i = 0; i < count; i++)
          SizedBox(
            width: 320,
            child: MonoVideoPlayer(label: 'Bag $i', playback: item),
          ),
      ],
    );
    await tester.pumpMono(page(1));
    await tester.tap(named('Full screen'));
    await tester.pumpAndSettle();
    await tester.pumpMono(page(2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(named('Exit full screen').hitTestable());
    await tester.pumpAndSettle();
    expect(view, findsNWidgets(2));
  });

  testWidgets('video-player/role: the options of the sound at the start, and the change of the user', (tester) async {
    final item = video();
    final changes = <bool>[];
    await tester.pumpMono(
      MonoVideoPlayer(label: 'Bag', playback: item, initialMuted: true, onMutedChanged: changes.add),
    );
    expect(item.calls, ['muted true']);
    await tester.tap(named('Turn on sound'));
    await tester.next();
    expect(changes, [false]);
    expect(item.calls, ['muted true', 'muted false']);
    // The option of the user comes before the one of the app.
    await tester.pumpMono(const SizedBox());
    await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: item, initialMuted: true));
    expect(named('Turn off sound'), findsOneWidget);
    // A new video with no option gets the one of the player.
    await tester.tap(named('Turn off sound'));
    await tester.next();
    final second = video();
    await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: second));
    expect(second.calls, ['muted true']);
  });

  testWidgets('video-player/hide: an action of a screen reader on a control that does not show shows the controls', (
    tester,
  ) async {
    final item = video();
    await tester.pumpMono(
      MonoVideoPlayer(label: 'Bag', playback: item),
      around: pointer,
    );
    await tester.tap(named('Play video').first);
    await tester.next();
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(shows(tester), isFalse);
    // The pointer still goes through to the picture.
    expect(named('Turn off sound').hitTestable(), findsNothing);
    tester.semantics.tap(find.semantics.byLabel('Turn off sound'));
    await tester.next();
    expect(shows(tester), isTrue);
    expect(item.calls.last, 'muted true');
    await tester.pumpMono(const SizedBox());
  });

  testWidgets('video-player/full-screen: a turn of the phone in an app shell keeps the full screen', (tester) async {
    final item = video();
    Widget page() => MonoAppShell(
      label: 'Main',
      currentIndex: 0,
      onSelected: (_) {},
      groups: [
        MonoDestinationGroup(
          destinations: [
            for (final name in ['Home', 'Orders', 'Products'])
              MonoDestination(label: name, icon: const MonoIcon(MonoIcons.search)),
          ],
        ),
      ],
      builder: (_, index) => Center(
        child: MonoVideoPlayer(label: 'Bag $index', playback: item),
      ),
    );
    await tester.pumpMono(page(), alignment: null);
    await tester.tap(named('Play video').first);
    await tester.next();
    await tester.tap(named('Full screen').first);
    await tester.pumpAndSettle();
    await tester.pumpMono(page(), alignment: null, around: const Around(size: Size(844, 390)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(named('Exit full screen'), findsOneWidget);
    expect(item.state.isPlaying, isTrue);
  });

  testWidgets('video-player/full-screen: Escape closes it also while a tooltip shows', (tester) async {
    await tester.pumpMono(
      MonoVideoPlayer(label: 'Bag', playback: video()),
      around: pointer,
    );
    await tester.tab(times: 4);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(named('Exit full screen'), findsWidgets);
    await tester.tab(back: true);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(named('Exit full screen'), findsNothing);
  });

  testWidgets('video-player/full-screen: the app removes all pages while it is open', (tester) async {
    final item = video();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(
      MonoVideoPlayer(label: 'Bag', playback: item),
      around: pointer,
      navigatorKey: navigator,
    );
    await tester.tapAt(tester.getTopLeft(player) + const Offset(20, 20), kind: PointerDeviceKind.mouse);
    await tester.next();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pumpAndSettle();
    expect(named('Exit full screen'), findsOneWidget);
    unawaited(
      navigator.currentState!.pushAndRemoveUntil(
        PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox()),
        (_) => false,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(item.state.isPlaying, isFalse);
  });

  testWidgets('video-player/full-screen: a dialog of the app above it, and the player goes away', (tester) async {
    final item = video();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(
      MonoVideoPlayer(label: 'Bag', playback: item),
      navigatorKey: navigator,
    );
    await tester.tap(named('Full screen'));
    await tester.pumpAndSettle();
    unawaited(
      navigator.currentState!.push(PageRouteBuilder<void>(opaque: false, pageBuilder: (_, _, _) => const Text('Over'))),
    );
    await tester.pumpAndSettle();
    await tester.pumpMono(const SizedBox(), navigatorKey: navigator);
    await tester.pumpAndSettle();
    expect(find.text('Over'), findsOneWidget);
    expect(view, findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final isTold in [true, false]) {
    testWidgets('video-player/size: a new ratio of the picture shows with no other change, '
        '${isTold ? 'the app calls notifyListeners' : 'the app sets the same state'}', (tester) async {
      final item = _TurningVideo();
      addTearDown(item.dispose);
      await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: item));
      item.turn(isTold: isTold);
      await tester.next();
      final size = tester.getSize(
        find.byWidgetPredicate((widget) => widget is ColoredBox && widget.key == const ValueKey('picture')),
      );
      expect(size.aspectRatio, closeTo(9 / 16, 0.01));
    });
  }

  testWidgets('video-player/captions: a line of Arabic text in an English app, 200 %, above the controls', (
    tester,
  ) async {
    final item = video();
    await tester.pumpMono(
      MonoVideoPlayer(label: 'Bag', playback: item, hasCaptions: true, initialCaptions: true),
      around: const Around(textSize: 2),
    );
    await tester.tap(named('Play video'));
    item.send(item.state.copyWith(caption: '\u0645\u0631\u062D\u0628\u0627 Sam!'));
    await tester.next();
    expect(tester.getRect(panel).bottom, lessThan(tester.getRect(timeline).bottom - 16));
    final paragraph = tester.widget<RichText>(find.descendant(of: panel, matching: find.byType(RichText)));
    expect(paragraph.textDirection, TextDirection.rtl);
  });

  testWidgets('video-player/size: a time after the length of the app shows complete', (tester) async {
    final item = video(null)..send(const MonoPlaybackState(position: Duration(minutes: 12, seconds: 3)));
    await tester.pumpMono(
      SizedBox(
        width: 288,
        child: MonoVideoPlayer(label: 'Bag', playback: item, hasCaptions: true),
      ),
      around: const Around(textSize: 2),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('video-player/timeline: the player goes away and fails to be there during a drag', (tester) async {
    await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: video()));
    final finger = await tester.startGesture(tester.getCenter(timeline));
    await finger.moveBy(const Offset(40, 0));
    await tester.pump();
    await tester.pumpMono(const SizedBox());
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('video-player/full-screen: two quick presses of F give no error, and the player stays on the page', (
    tester,
  ) async {
    await tester.pumpMono(
      MonoVideoPlayer(label: 'Bag', playback: video()),
      around: pointer,
    );
    await tester.tapAt(tester.getTopLeft(player) + const Offset(20, 20), kind: PointerDeviceKind.mouse);
    await tester.next();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(view, findsOneWidget);
  });

  testWidgets('video-player/full-screen: two quick presses of the button give no error', (tester) async {
    await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: video()));
    final place = tester.getCenter(named('Full screen'));
    await tester.tapAt(place);
    await tester.tapAt(place);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(view, findsOneWidget);
  });

  testWidgets('video-player/full-screen: with a GlobalKey of the app, a different layout keeps the full screen', (
    tester,
  ) async {
    final item = video();
    final key = GlobalKey();
    Widget page() => Builder(
      builder: (context) {
        final play = MonoVideoPlayer(key: key, label: 'Bag', playback: item);
        return MediaQuery.sizeOf(context).width < 768
            ? Column(children: [play])
            : Row(children: [Expanded(child: play)]);
      },
    );
    await tester.pumpMono(page());
    await tester.tap(named('Play video'));
    await tester.next();
    await tester.tap(named('Full screen'));
    await tester.pumpAndSettle();
    await tester.pumpMono(page(), around: const Around(size: Size(844, 390)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(named('Exit full screen'), findsOneWidget);
    expect(item.state.isPlaying, isTrue);
  });

  testWidgets('video-player/full-screen: after a failure, the key F closes it', (tester) async {
    final item = video();
    await tester.pumpMono(
      MonoVideoPlayer(label: 'Bag', playback: item),
      around: pointer,
    );
    await tester.tapAt(tester.getTopLeft(player) + const Offset(20, 20), kind: PointerDeviceKind.mouse);
    await tester.next();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pumpAndSettle();
    item.fail();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: player, matching: view),
      findsOneWidget,
      reason: 'F closes the full screen',
    );
  });

  testWidgets('video-player/hide: controls that go away during a press of a finger do not lose the press', (
    tester,
  ) async {
    final item = video();
    await tester.pumpMono(MonoVideoPlayer(label: 'Bag', playback: item));
    await tester.tap(named('Play video'));
    await tester.next();
    await tester.pump(const Duration(milliseconds: 2500));
    final finger = await tester.startGesture(tester.getCenter(timeline));
    await tester.pump(const Duration(seconds: 2));
    await finger.moveBy(const Offset(30, 0));
    await finger.moveBy(const Offset(30, 0));
    await tester.pump(const Duration(seconds: 5));
    expect(shows(tester), isTrue);
    await finger.up();
    await tester.next();
    expect(item.count('seek'), 1);
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('video-player/full-screen: the app replaces the full screen with a different page', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(
      MonoVideoPlayer(label: 'Bag', playback: video()),
      navigatorKey: navigator,
    );
    await tester.tap(named('Full screen'));
    await tester.pumpAndSettle();
    unawaited(
      navigator.currentState!.pushReplacement(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const Text('Next'))),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(view, findsOneWidget);
    expect(named('Full screen'), findsOneWidget);
  });

  testWidgets('video-player/captions: the option of the user stays when the player comes back in a list', (
    tester,
  ) async {
    final item = video();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(
      ListView(
        controller: scroll,
        children: [
          MonoVideoPlayer(label: 'Bag', playback: item, hasCaptions: true),
          for (var i = 0; i < 40; i++) const SizedBox(height: 200),
        ],
      ),
      alignment: null,
    );
    await tester.tap(named('Captions'));
    await tester.next();
    scroll.jumpTo(5000);
    await tester.pumpAndSettle();
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    final isOn = tester.semanticsOf(named('Captions')).flagsCollection.isToggled.toBoolOrNull() ?? false;
    // The library still loads the captions, thus the control tells an incorrect state.
    expect(isOn, item.calls.lastWhere((call) => call.startsWith('captions')) == 'captions true');
  });

  for (final textSize in [1.0, 2.0, 3.0]) {
    testWidgets('video-player/size: the center does not cover the timeline of a 480 px player, text $textSize', (
      tester,
    ) async {
      final item = video(5400)..playTo(3700);
      await tester.pumpMono(
        SizedBox(
          width: 480,
          child: MonoVideoPlayer(label: 'Bag', playback: item, hasCaptions: true, onPictureInPicture: () {}),
        ),
        around: Around(size: const Size(800, 800), textSize: textSize),
      );
      final line = tester.getRect(find.byType(VideoTimeline));
      expect(tester.getRect(find.byType(VideoCenterButton)).bottom, lessThanOrEqualTo(line.top));
    });
  }
}

class _MutedVideo extends FakeVideo {
  _MutedVideo(this.onMuted);

  final ValueChanged<bool> onMuted;

  @override
  void setMuted(bool muted) => onMuted(muted);
}

/// A pretend library with the behavior of video_player: one object with values, which tells each change.
class _Library extends ChangeNotifier {
  bool playing = false, buffering = false, completed = false, ready = false;
  String? problem;
  Duration position = Duration.zero, duration = Duration.zero, buffered = Duration.zero;
  Size size = Size.zero;

  Future<void> open() async {
    ready = true;
    problem = null;
    duration = const Duration(seconds: 45);
    size = const Size(1920, 1080);
    position = Duration.zero;
    notifyListeners();
  }

  void at(int ms, {bool completed = false}) {
    position = Duration(milliseconds: ms);
    this.completed = completed;
    if (completed) playing = false;
    notifyListeners();
  }

  void error() {
    problem = 'network';
    playing = false;
    notifyListeners();
  }

  Future<void> play() async {
    playing = true;
    notifyListeners();
  }

  Future<void> pause() async {
    playing = false;
    notifyListeners();
  }

  Future<void> seekTo(Duration to) async {
    await Future<void>.value();
    position = to;
    completed = false;
    notifyListeners();
  }

  void setVolume(double _) {}
}

/// The wrapper that a developer writes from the comments of [MonoVideoPlayback].
class _LibraryVideo extends MonoVideoPlayback {
  _LibraryVideo(this._library) {
    _library.addListener(_tell);
    _tell();
  }

  final _Library _library;

  void _tell() => state = MonoPlaybackState(
    isPlaying: _library.playing,
    isWaiting: !_library.ready || _library.buffering,
    isEnded: _library.completed,
    isFailed: _library.problem != null,
    position: _library.position,
    duration: _library.ready ? _library.duration : null,
    loaded: _library.buffered,
  );

  @override
  double? get aspectRatio => _library.ready ? _library.size.aspectRatio : null;

  @override
  Widget buildPicture(BuildContext context) => const SizedBox.expand();

  @override
  Future<void> load() => _library.open();

  @override
  void play() => unawaited(_library.play());

  @override
  void pause() => unawaited(_library.pause());

  @override
  Future<void> seek(Duration position) => _library.seekTo(position);

  @override
  void setMuted(bool muted) => _library.setVolume(muted ? 0 : 1);

  @override
  void dispose() {
    _library
      ..removeListener(_tell)
      ..dispose();
    super.dispose();
  }
}

class _TurningVideo extends FakeVideo {
  double _ratio = 16 / 9;

  @override
  double get aspectRatio => _ratio;

  void turn({required bool isTold}) {
    _ratio = 9 / 16;
    // The wrapper of a library sets the state at each change of the library.
    isTold ? notifyListeners() : send(state.copyWith());
  }
}

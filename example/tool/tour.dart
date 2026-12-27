// A tour of all pages of the gallery on a real device. A person or a script starts it, and it needs no touch.
//
//   cd example
//   flutter run -t tool/tour.dart -d <device>                          one round with the usual look
//   flutter run -t tool/tour.dart -d <device> --dart-define=TOUR=all   two more rounds: a text of 200 %, and right to left in the light theme
//   flutter run --profile -t tool/tour.dart -d <device>                the true times of the frames
//
// The tour opens each page in the app of lib/main.dart, scrolls it to its end and back, and goes back to the list. Each line in the
// log starts with `TOUR `: one line for each page and one for each of its errors, then the summary, and `TOUR END`. At the end, the
// screen also shows the result.
//
// A debug build finds more errors, because it has the assertions. Its times can only compare the pages with each other, and the first
// round is the slowest, because a debug build compiles the code of a page when the page opens for the first time.
//
// A frame is slow when its build or its raster needs more time than the display gives for one frame. A frame is lost when the display
// shows no new picture while the page scrolls. Many lost frames with no slow frame show that a different part needs the time, for example
// the data for a screen reader. A phone makes this data only for a screen reader or a similar service, but the iOS simulator always does.
//
// Set the automatic lock of a phone to Never before the start, because a locked phone shows no frames.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_gallery/gallery.dart';
import 'package:monorithm_gallery/home.dart';
import 'package:monorithm_gallery/main.dart';
import 'package:monorithm_gallery/pages.g.dart' as gallery;
import 'package:monorithm_gallery/settings.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final tour = Tour(rounds: const String.fromEnvironment('TOUR') == 'all' ? TourRound.values : const [TourRound.usual]);
  runApp(tour.app);
  unawaited(tour.run());
}

/// The look of the app in one round of the tour.
enum TourRound {
  /// The dark theme with the text size of the device.
  usual('the usual look'),

  /// A text of 200 %.
  largeText('a text of 200 %'),

  /// The layout from right to left, in the light theme.
  rightToLeft('right to left, light');

  const TourRound(this.title);

  /// The name in the result.
  final String title;

  /// Changes [settings] to this look.
  void apply(GallerySettings settings) => settings
    ..textSize = this == largeText ? 2 : null
    ..direction = this == rightToLeft ? TextDirection.rtl : TextDirection.ltr
    ..brightness = this == rightToLeft ? Brightness.light : Brightness.dark;
}

/// The first line of an error, and its first place in the package, for example `lib/src/components/switch/switch.dart:90:7`.
typedef TourError = ({String text, String place});

/// What the tour found on one page in one round.
class TourVisit {
  /// Starts with no frame and no error.
  TourVisit(this.name, this.round);

  /// The name of the page, for example `phone-field`.
  final String name;

  /// The round of this visit.
  final TourRound round;

  /// How often each error came.
  final Map<TourError, int> errors = {};

  /// How far the page scrolled, in logical pixels. It is 0 for a page that fits the screen.
  double distance = 0;

  /// The number of the frames.
  int frames = 0;

  /// The number of the frames that needed more time than the display gives for one.
  int slowFrames = 0;

  /// The number of the frames that the display showed with no new picture while the page scrolled.
  int lostFrames = 0;

  /// The longest time for the build and the layout of a frame.
  Duration slowestBuild = Duration.zero;

  /// The longest time for the drawing of a frame.
  Duration slowestRaster = Duration.zero;

  /// The longest time of a frame in one of its two parts.
  Duration get slowest => slowestBuild > slowestRaster ? slowestBuild : slowestRaster;

  /// Adds a frame. The display gives [limit] for each one.
  void addFrame(FrameTiming timing, Duration limit) {
    final build = timing.buildDuration;
    final raster = timing.rasterDuration;
    frames++;
    // The device builds the next frame while it draws this one, thus each of the two parts has the full time.
    if (build > limit || raster > limit) slowFrames++;
    if (build > slowestBuild) slowestBuild = build;
    if (raster > slowestRaster) slowestRaster = raster;
  }

  /// Adds the [time] between two frames of the scroll. The display gives [limit] for each one.
  void addScrollStep(Duration time, Duration limit) =>
      lostFrames += math.max(0, (time.inMicroseconds / limit.inMicroseconds).round() - 1);

  /// The times in one line.
  String get times {
    String ms(Duration time) => '${(time.inMicroseconds / 1000).toStringAsFixed(1)} ms';
    return '$slowFrames of $frames frames slow, $lostFrames lost, build ${ms(slowestBuild)}, raster ${ms(slowestRaster)}';
  }

  @override
  String toString() {
    final count = switch (errors.length) {
      0 => 'no errors',
      1 => '1 error',
      final more => '$more errors',
    };
    return '$name: $count, scrolled ${distance.round()} px, $times';
  }
}

/// Opens the pages of the gallery one after the other, and collects their errors and the times of their frames.
class Tour {
  /// Visits [pages] in each of [rounds], and gives each line of the result to [write]. The default is all pages, and the log.
  Tour({List<GalleryPage>? pages, this.rounds = const [TourRound.usual], this.write}) : pages = pages ?? gallery.pages;

  /// The pages.
  final List<GalleryPage> pages;

  /// The rounds.
  final List<TourRound> rounds;

  /// Gets each line of the result. Null: the log.
  final void Function(String line)? write;

  /// The visits until now.
  final List<TourVisit> visits = [];

  final GallerySettings _settings = GallerySettings()..sound = MonoSoundLevel.off;
  final GlobalKey<NavigatorState> _navigator = GlobalKey();

  /// The real app, with no sounds.
  late final Widget app = GalleryApp(settings: _settings, navigatorKey: _navigator);

  /// The speed of the scroll in logical pixels for each second. A finger is often faster.
  static const double _speed = 1500;

  /// The time with no frame after which a page is quiet. The times of the frames come in groups: after 100 ms, and after one second in
  /// a release build.
  static const Duration _pause = Duration(milliseconds: kReleaseMode ? 1200 : 200);

  void _write(String line) => (write ?? debugPrint).call(line);

  /// Makes the tour. The app must be on the screen, or it must come with the next frame.
  Future<void> run() async {
    final binding = WidgetsBinding.instance;
    final platform = binding.platformDispatcher;
    final (onError, onPlatformError) = (FlutterError.onError, platform.onError);
    FlutterError.onError = _addError;
    platform.onError = (error, stack) {
      _addError(FlutterErrorDetails(exception: error, stack: stack, library: 'the gallery'));
      return true;
    };
    binding.addTimingsCallback(_addFrames);
    try {
      for (final round in rounds) {
        _write('TOUR ROUND ${round.index + 1}: ${round.title}');
        // The list of the pages is the first visit.
        for (final (index, page) in [null, ...pages].indexed) {
          final visit = TourVisit(page?.route.substring(1) ?? 'home', round);
          visits.add(visit);
          await _visit(page, round);
          _write('TOUR ${round.index + 1}.$index/${pages.length} $visit');
          for (final MapEntry(key: error, value: count) in visit.errors.entries) {
            _write('TOUR ${round.index + 1}.$index ERROR $count x ${error.text} | ${error.place}');
          }
        }
      }
    } finally {
      binding.removeTimingsCallback(_addFrames);
      FlutterError.onError = onError;
      platform.onError = onPlatformError;
    }
    final mode = kDebugMode ? 'debug' : (kProfileMode ? 'profile' : 'release');
    final reader = SemanticsBinding.instance.semanticsEnabled ? 'on' : 'off';
    _write(
      'TOUR SUMMARY ${visits.length} visits, ${errors.length} errors, a $mode build, '
      '${(1000000 / _limit.inMicroseconds).round()} frames for each second, the data for a screen reader is $reader',
    );
    for (final line in errors) {
      _write('TOUR ERROR $line');
    }
    for (final (index, line) in slowest.indexed) {
      _write('TOUR SLOW ${index + 1}. $line');
    }
    for (final (index, line) in leastSmooth.indexed) {
      _write('TOUR LOST ${index + 1}. $line');
    }
    _write('TOUR END');
    TourRound.usual.apply(_settings);
    unawaited(_navigator.currentState?.push(MonoPageRoute<void>(builder: (_) => PageScreen(_result))));
  }

  /// Opens [page], scrolls it, and goes back. Null is the list of the pages, with the look of a new [round].
  Future<void> _visit(GalleryPage? page, TourRound round) async {
    try {
      if (page == null) {
        round.apply(_settings);
      } else {
        unawaited(_navigator.currentState!.pushNamed(page.route));
      }
      await _untilQuiet();
      await _scroll();
      if (page != null) await _navigator.currentState!.maybePop();
    } on Object catch (error, stack) {
      _addError(FlutterErrorDetails(exception: error, stack: stack, library: 'the tour'));
    }
    await _untilQuiet();
    final navigator = _navigator.currentState;
    if (navigator == null || !navigator.canPop()) return;
    // The page did not close, because it asks a question first, for example about changes that are not saved.
    navigator.popUntil((route) => route.isFirst);
    await _untilQuiet();
  }

  /// Waits until no frame comes. Some pages have a motion with no end, thus the wait has a limit.
  Future<void> _untilQuiet() async {
    final binding = SchedulerBinding.instance;
    for (var i = 0; i < 12; i++) {
      final last = binding.currentSystemFrameTimeStamp;
      await Future<void>.delayed(_pause);
      if (binding.currentSystemFrameTimeStamp == last && !binding.hasScheduledFrame) return;
    }
  }

  /// Scrolls the page to its end and back.
  Future<void> _scroll() async {
    final scrollable = _largestScrollable();
    if (scrollable == null) return;
    Future<void> move(double Function(ScrollPosition position) to) async {
      if (!scrollable.mounted) return;
      final position = scrollable.position;
      final distance = (to(position) - position.pixels).abs();
      final time = Duration(milliseconds: (distance / _speed * 1000).round().clamp(100, 6000));
      final visit = visits.last;
      Duration? last;
      void step() {
        final now = SchedulerBinding.instance.currentSystemFrameTimeStamp;
        if (last case final before?) visit.addScrollStep(now - before, _limit);
        last = now;
      }

      position.addListener(step);
      await position.animateTo(to(position), duration: time, curve: Curves.easeInOut);
      position.removeListener(step);
    }

    // A list that makes its rows during the scroll can become longer.
    for (var i = 0; i < 3 && scrollable.mounted && scrollable.position.extentAfter > 1; i++) {
      await move((position) => position.maxScrollExtent);
      visits.last.distance = scrollable.position.extentBefore;
    }
    await _untilQuiet();
    await move((position) => position.minScrollExtent);
  }

  /// The largest part of the open page that can scroll down. Null: the page has none.
  ScrollableState? _largestScrollable() {
    BuildContext? page;
    // This gives the route at the top and closes nothing.
    _navigator.currentState!.popUntil((route) {
      if (route is ModalRoute) page = route.subtreeContext;
      return true;
    });
    final screen = _navigator.currentContext!.size!;
    ScrollableState? largest;
    var area = 0.0;
    void visit(Element element) {
      if (element case StatefulElement(:final ScrollableState state)) {
        final position = state.position;
        final canScroll =
            position.axis == Axis.vertical &&
            position.hasContentDimensions &&
            position.maxScrollExtent - position.minScrollExtent > 1;
        if (canScroll) {
          if (element.findRenderObject() case RenderBox(hasSize: true, :final size)) {
            // A sample can be larger than the screen, for example the frame of a tablet.
            final visible = math.min(size.width, screen.width) * math.min(size.height, screen.height);
            if (visible > area) {
              largest = state;
              area = visible;
            }
          }
        }
      }
      element.debugVisitOnstageChildren(visit);
    }

    page?.visitChildElements(visit);
    return largest;
  }

  /// The time that the display gives for one frame.
  Duration get _limit {
    final rate = WidgetsBinding.instance.platformDispatcher.displays.firstOrNull?.refreshRate ?? 0;
    return Duration(microseconds: 1000000 ~/ (rate > 0 ? rate : 60));
  }

  void _addFrames(List<FrameTiming> timings) {
    for (final timing in timings) {
      visits.last.addFrame(timing, _limit);
    }
  }

  void _addError(FlutterErrorDetails details) {
    final error = (text: details.exceptionAsString().trim().split('\n').first.trim(), place: placeOf(details));
    final count = visits.last.errors.update(error, (count) => count + 1, ifAbsent: () => 1);
    // The log gets the full text of each error one time.
    if (count == 1) FlutterError.dumpErrorToConsole(details, forceReport: true);
  }

  /// Each error with its page and its rounds.
  List<String> get errors {
    final rounds = <(String, TourError), List<String>>{};
    for (final visit in visits) {
      for (final error in visit.errors.keys) {
        (rounds[(visit.name, error)] ??= []).add(visit.round.title);
      }
    }
    return [
      for (final MapEntry(key: (name, error), value: titles) in rounds.entries)
        '$name (${titles.join('; ')}): ${error.text} | ${error.place}',
    ];
  }

  /// The ten pages with the slowest frame, each in its slowest round.
  List<String> get slowest => _top((visit) => visit.slowest.inMicroseconds);

  /// The ten pages that lost the most frames, each in its worst round.
  List<String> get leastSmooth => _top((visit) => visit.lostFrames);

  List<String> _top(int Function(TourVisit visit) value) {
    final names = <String>{};
    final sorted = visits.where((visit) => value(visit) > 0).toList()..sort((a, b) => value(b).compareTo(value(a)));
    return [
      for (final visit in sorted.where((visit) => names.add(visit.name)).take(10))
        '${visit.name} (${visit.round.title}): ${visit.times}',
    ];
  }

  late final GalleryPage _result = GalleryPage(
    title: 'Result of the tour',
    group: GalleryGroup.base,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (title, lines) in [
          ('Errors: ${errors.length}', errors),
          ('The slowest pages', slowest),
          ('The pages that lost the most frames', leastSmooth),
        ])
          GallerySection(
            title: title,
            children: [for (final line in lines) MonoText(line, size: MonoTextSize.small)],
          ),
      ],
    ),
  );
}

final RegExp _inPackage = RegExp(r'package:monorithm_ui/(\S+?\.dart:\d+(?::\d+)?)');
final RegExp _inGallery = RegExp(r'package:monorithm_gallery/(\S+?\.dart:\d+(?::\d+)?)');
final RegExp _ofWidget = RegExp(r'file://\S*?/((?:lib/src|example|test|tool)/\S+?\.dart:\d+(?::\d+)?)');

/// The first place of an error in the package. A layout error has no such line, but in a debug build it tells the file of its widget.
/// The place never has a folder of the computer.
String placeOf(FlutterErrorDetails details) {
  final stack = '${details.stack ?? ''}';
  if (_inPackage.firstMatch(stack)?[1] case final place?) return 'lib/$place';
  if (_ofWidget.firstMatch(details.toString())?[1] case final place?) return place;
  if (_inGallery.firstMatch(stack)?[1] case final place?) return 'example/lib/$place';
  return 'no place in the package';
}

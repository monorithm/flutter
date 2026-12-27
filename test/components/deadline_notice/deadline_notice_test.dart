import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/deadline_notice/deadline_notice.dart';
import 'package:monorithm_ui/src/components/deadline_notice/deadline_time.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/l10n/formats.dart';

import '../../common/common_tests.dart';

void main() {
  final start = DateTime(2026, 10, 24, 12);
  late DateTime now;
  setUp(() {
    now = start;
    deadlineClock = () => now;
  });
  tearDown(() => deadlineClock = DateTime.now);

  // Moves the clock of the device and the timers.
  Future<void> wait(WidgetTester tester, Duration time) async {
    now = now.add(time);
    await tester.pump(time);
    await tester.pump();
  }

  Finder notice() => find.byType(MonoDeadlineNotice);
  Finder action() => find.byType(MonoButton);
  Finder box() => find.descendant(of: notice(), matching: find.byType(DecoratedBox)).first;
  BoxDecoration look(WidgetTester tester) => tester.widget<DecoratedBox>(box()).decoration as BoxDecoration;
  Color? iconColor(WidgetTester tester) =>
      tester.widget<MonoIcon>(find.descendant(of: notice(), matching: find.byType(MonoIcon))).color;
  RenderParagraph text(WidgetTester tester, Pattern value) => tester.renderObject(
    find.descendant(of: find.textContaining(value), matching: find.byType(RichText), matchRoot: true).first,
  );

  Widget build(
    Duration left, {
    Key? key,
    String? reference = 'Order 10421',
    bool showTime = true,
    MonoDeadlineZone? zone,
    ValueChanged<MonoDeadlineNoticeTone>? onToneChanged,
    VoidCallback? onPressed,
    bool hasAction = true,
    String title = 'Send the evidence before',
  }) => MonoDeadlineNotice(
    key: key,
    deadline: start.add(left),
    title: (date) => '$title $date',
    reference: reference,
    showTime: showTime,
    timeZone: zone,
    onToneChanged: onToneChanged,
    action: hasAction ? MonoDeadlineNoticeAction(label: 'Send evidence', onPressed: onPressed ?? () {}) : null,
  );

  testWidgets('deadline-notice/content deadline-notice/neutral: the end date, the time that remains, and a border', (
    tester,
  ) async {
    await tester.pumpMono(build(const Duration(days: 6)));
    final color = tester.monoAt(notice()).color;
    expect(find.text('Send the evidence before Oct 30, 12:00\u202fPM'), findsOne);
    expect(find.textContaining('6 days left'), findsOne);
    expect(tester.spoken(), [
      'Send the evidence before Oct 30, 12:00\u202fPM\n6 days left \u00b7 Order 10421',
      'Send evidence',
    ]);
    expect(look(tester).color, color.surface);
    expect(look(tester).border, Border.all(color: color.line));
    expect(iconColor(tester), color.fg2);
    expect(text(tester, 'before').text.style!.color, color.fgStrong);
    expect(text(tester, 'days left').text.style!.color, color.fgMuted);
    // 2 days and 1 minute is more than 2 days.
    await tester.pumpMono(build(const Duration(days: 2, minutes: 1), key: UniqueKey()));
    expect(look(tester).color, color.surface);
    expect(find.textContaining('2 days left'), findsOne);
  });

  testWidgets('deadline-notice/warning: with 2 days or less, the soft fill and the warning color', (tester) async {
    for (final left in [const Duration(days: 2), const Duration(seconds: 1)]) {
      await tester.pumpMono(build(left, key: UniqueKey()));
      final color = tester.monoAt(notice()).color;
      expect(look(tester).color, color.warningSoft);
      expect(look(tester).border, isNull);
      expect(iconColor(tester), color.warningText);
      expect(text(tester, 'left').text.style!.color, color.warningText);
      expect(text(tester, 'before').text.style!.color, color.fgStrong);
    }
  });

  testWidgets('deadline-notice/danger deadline-notice/action: after the end, the text tells it and the action stops', (
    tester,
  ) async {
    var presses = 0;
    final moments = await tester.pumpMono(build(const Duration(days: -1), onPressed: () => presses++));
    final color = tester.monoAt(notice()).color;
    const ended = 'The time ended on Oct 23, 12:00\u202fPM';
    expect(find.text(ended), findsOne);
    expect(find.textContaining('Ended'), findsOne);
    expect(look(tester).color, color.dangerSoft);
    expect(iconColor(tester), color.dangerText);
    expect(text(tester, 'Ended').text.style!.color, color.dangerText);
    await tester.tab();
    expect(
      tester.getSemantics(action()),
      isSemantics(label: 'Send evidence', hint: ended, isEnabled: false, isFocused: true),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tap(action());
    await tester.pumpAndSettle();
    expect(presses, 0);
    expect(moments, isEmpty);
  });

  testWidgets('the app can give the title after the end', (tester) async {
    await tester.pumpMono(
      MonoDeadlineNotice(
        deadline: start,
        title: (date) => 'Confirm before $date',
        endedTitle: (date) => 'The time to confirm ended on $date',
        showTime: false,
      ),
    );
    expect(find.text('The time to confirm ended on Oct 24'), findsOne);
  });

  group('deadline-notice/focus-stays:', () {
    String? focused() {
      final button = FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<MonoButton>();
      return button == null ? null : (button.child as Text).data;
    }

    Widget page({required bool shows, required bool hasAction}) => FocusHome(
      child: Column(
        children: [
          MonoButton(onPressed: () {}, child: const Text('Before')),
          if (shows) build(const Duration(days: 1), hasAction: hasAction),
          MonoButton(onPressed: () {}, child: const Text('Next')),
        ],
      ),
    );

    testWidgets('when the action goes away, the notice gets the focus', (tester) async {
      await tester.pumpMono(page(shows: true, hasAction: true));
      await tester.tab(times: 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpMono(page(shows: true, hasAction: false));
      await tester.pumpAndSettle();
      final home = FocusManager.instance.primaryFocus!.context!;
      expect(home.findAncestorWidgetOfExactType<MonoDeadlineNotice>(), isNotNull);
      await tester.tab();
      expect(focused(), 'Next');
    });

    testWidgets('when the notice goes away after a key, the nearest control gets the focus', (tester) async {
      await tester.pumpMono(page(shows: true, hasAction: true));
      await tester.tab(times: 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpMono(page(shows: false, hasAction: true));
      await tester.pumpAndSettle();
      expect(focused(), 'Next');
    });

    testWidgets('when the notice goes away after a press, the part around it gets the focus', (tester) async {
      await tester.pumpMono(page(shows: true, hasAction: true));
      await tester.tab(times: 2);
      await tester.click(action().at(1));
      await tester.pumpMono(page(shows: false, hasAction: true));
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'focus home');
    });
  });

  testWidgets('deadline-notice/remaining: days, then hours, then minutes, and never more than the true time', (
    tester,
  ) async {
    for (final (left, words) in [
      (const Duration(days: 3) - const Duration(seconds: 1), '2 days left'),
      (const Duration(hours: 47), '1 day left'),
      (const Duration(days: 1), '1 day left'),
      (const Duration(hours: 24) - const Duration(seconds: 1), '23 hours left'),
      (const Duration(minutes: 119), '1 hour left'),
      (const Duration(minutes: 60) - const Duration(seconds: 1), '59 minutes left'),
      (const Duration(seconds: 119), '1 minute left'),
      (const Duration(seconds: 59), 'Less than 1 minute left'),
      (Duration.zero, 'Ended'),
    ]) {
      await tester.pumpMono(build(left, key: UniqueKey(), reference: null));
      expect(find.text(words), findsOne, reason: '$left');
    }
  });

  testWidgets('deadline-notice/update: it updates itself and ends at the end of the time', (tester) async {
    final tones = <MonoDeadlineNoticeTone>[];
    await tester.pumpMono(build(const Duration(days: 2, minutes: 2), reference: null, onToneChanged: tones.add));
    await wait(tester, const Duration(minutes: 1, milliseconds: 1));
    expect(tones, isEmpty);
    await wait(tester, const Duration(minutes: 1, milliseconds: 1));
    expect(tones, [MonoDeadlineNoticeTone.warning]);
    await tester.pumpMono(build(const Duration(minutes: 4), reference: null, onToneChanged: tones.add));
    expect(find.text('1 minute left'), findsOne, reason: 'A new end reads the clock again');
    await wait(tester, const Duration(minutes: 1));
    expect(find.text('Less than 1 minute left'), findsOne);
    now = start.add(const Duration(minutes: 4));
    await tester.pump(const Duration(seconds: 59, milliseconds: 998));
    await tester.pump();
    expect(find.text('Ended'), findsOne);
    expect(tones, [MonoDeadlineNoticeTone.warning, MonoDeadlineNoticeTone.danger]);
    // No timer stays after the end.
  });

  testWidgets('deadline-notice/update: after a sleep of the device, it shows the true time at once', (tester) async {
    await tester.pumpMono(build(const Duration(hours: 5), reference: null));
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    now = now.add(const Duration(hours: 3));
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(find.text('2 hours left'), findsOne);
  });

  testWidgets('deadline-notice/update: a press after the end does not start the action', (tester) async {
    var presses = 0;
    await tester.pumpMono(build(const Duration(minutes: 5), onPressed: () => presses++));
    await tester.tap(action());
    await tester.pumpAndSettle();
    expect(presses, 1);
    now = start.add(const Duration(minutes: 6));
    await tester.tap(action());
    await tester.pumpAndSettle();
    expect(presses, 1);
    expect(find.textContaining('Ended'), findsOne);
  });

  testWidgets('deadline-notice/announce: a screen reader tells each change of the state one time', (tester) async {
    final told = <String>[];
    await tester.pumpMono(build(const Duration(days: 2, minutes: 1), reference: null));
    Iterable<String> live() => find
        .byWidgetPredicate((widget) => widget is Semantics && (widget.properties.liveRegion ?? false))
        .evaluate()
        .map((element) => (element.widget as Semantics).properties.label ?? '')
        .where((label) => label.isNotEmpty);
    expect(live(), isEmpty);
    for (var i = 0; i < 4; i++) {
      await wait(tester, const Duration(minutes: 1, milliseconds: 1));
      told.addAll(live());
      await tester.pump(const Duration(seconds: 3));
      now = now.add(const Duration(seconds: 3));
      expect(live(), isEmpty, reason: 'No old time stays there');
    }
    expect(told, ['Send the evidence before Oct 26, 12:01\u202fPM. 1 day left']);
  });

  testWidgets('deadline-notice/time-zone: the time of the limit, with the name of its time zone', (tester) async {
    final deadline = DateTime.utc(2026, 11, 2, 9);
    Widget zoned(MonoDeadlineZone? zone) =>
        MonoDeadlineNotice(key: UniqueKey(), deadline: deadline, title: (date) => date, timeZone: zone);
    final here = deadline.toLocal();
    await tester.pumpMono(zoned(MonoDeadlineZone('GMT+X', offset: here.timeZoneOffset + const Duration(hours: 3))));
    final there = DateTime(here.year, here.month, here.day, here.hour + 3, here.minute);
    const formats = MonoIntlFormats(Locale('en', 'US'));
    expect(find.text('${formats.dayMonth(there)}, ${formats.time(there)} GMT+X'), findsOne);
    await tester.pumpMono(zoned(MonoDeadlineZone('Here', offset: here.timeZoneOffset)));
    expect(find.textContaining('Here'), findsNothing);
    await tester.pumpMono(zoned(null));
    expect(find.text('${formats.dayMonth(here)}, ${formats.time(here)}'), findsOne);
  });

  testWidgets('deadline-notice/locale: the format of the locale, and the year when it is a different one', (
    tester,
  ) async {
    Widget dated(DateTime deadline, {bool showTime = true}) =>
        MonoDeadlineNotice(key: UniqueKey(), deadline: deadline, title: (date) => date, showTime: showTime);
    for (final (locale, short, year) in [
      (const Locale('en', 'GB'), '26 Oct, 14:05', '3 Jan 2027, 14:05'),
      (const Locale('de'), '26. Okt., 14:05', '3. Jan. 2027, 14:05'),
    ]) {
      await tester.pumpMono(dated(DateTime(2026, 10, 26, 14, 5)), around: Around(locale: locale));
      expect(find.text(short), findsOne);
      await tester.pumpMono(dated(DateTime(2027, 1, 3, 14, 5)), around: Around(locale: locale));
      expect(find.text(year), findsOne);
    }
    await tester.pumpMono(dated(DateTime(2027, 1, 3, 14, 5), showTime: false));
    expect(find.text('Jan 3, 2027'), findsOne);
  });

  testWidgets('deadline-notice/layout deadline-notice/direction: the clock, the texts, and the action', (tester) async {
    for (final direction in TextDirection.values) {
      final isLtr = direction == TextDirection.ltr;
      await tester.pumpMono(
        SizedBox(width: 480, child: build(const Duration(days: 6))),
        around: Around(size: Windows.tablet, direction: direction),
      );
      double x(double left, double right) => isLtr ? left : right;
      final at = tester.getRect(box());
      final clock = tester.getRect(find.descendant(of: notice(), matching: find.byType(MonoIcon)));
      final title = tester.getRect(find.textContaining('before'));
      final remaining = tester.getRect(find.textContaining('days left'));
      final button = tester.getRect(find.descendant(of: action(), matching: find.byType(FocusRing)).first);
      expect(clock.size, const Size.square(18));
      expect((x(clock.left, at.right) - x(at.left, clock.right)).abs(), 14);
      expect((x(title.left, clock.left) - x(clock.right, title.right)).abs(), 10);
      expect(remaining.top - title.bottom, closeTo(2, 0.01));
      expect(isLtr ? button.left > title.right : button.right < title.left, isTrue);
      expect((x(at.right, button.left) - x(button.right, at.left)).abs(), 14);
      expect(look(tester).borderRadius, BorderRadius.circular(10));
      expect(text(tester, 'before').textDirection, TextDirection.ltr);
      final mono = tester.monoAt(notice());
      expect(text(tester, 'before').text.style!.fontSize, mono.fontSize.small);
      expect(text(tester, 'days left').text.style!.fontSize, mono.fontSize.caption);
    }
  });

  testWidgets('deadline-notice/layout: a long text wraps, and an action with too little space goes below it', (
    tester,
  ) async {
    Future<bool> isBelow(double width, {double textSize = 1}) async {
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: build(const Duration(days: 6), key: UniqueKey()),
        ),
        around: Around(textSize: textSize),
      );
      expect(text(tester, 'before').didExceedMaxLines, isFalse);
      final size = tester.monoAt(notice()).fontSize.small;
      expect(tester.getSize(find.textContaining('before')).width, greaterThanOrEqualTo(11 * size * textSize));
      return tester.getRect(action()).top >= tester.getRect(find.textContaining('days left')).bottom;
    }

    expect(await isBelow(342), isFalse);
    expect(await isBelow(280), isTrue);
    expect(await isBelow(342, textSize: 1.6), isTrue);
  });

  testWidgets('deadline-notice/no-direct-feedback: the time emits nothing, and the action emits press', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final moments = await tester.pumpMono(build(const Duration(minutes: 2)));
    calls.clear();
    await tester.tap(action());
    await tester.pumpAndSettle();
    expect(moments, [moment(MonoMoment.press, 'button')]);
    await wait(tester, const Duration(minutes: 1, seconds: 1));
    now = start.add(const Duration(minutes: 3));
    await wait(tester, const Duration(minutes: 1));
    expect(find.textContaining('Ended'), findsOne);
    expect(moments, hasLength(1));
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  final samples = <String, WidgetBuilder>{
    for (final (name, left) in [
      ('neutral', const Duration(days: 6)),
      ('warning', const Duration(hours: 5)),
      ('danger', const Duration(days: -1)),
    ])
      name: (_) => build(left),
  };
  sizeTests('deadline-notice', samples);
  targetTests('deadline-notice', samples);
  contrastTests('deadline-notice', samples);
}

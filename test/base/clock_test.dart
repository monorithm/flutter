import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/clock.dart';

import '../common/mono_tester.dart';

void main() {
  testWidgets('the time changes each minute, and when the app shows again', (tester) async {
    addTearDown(() => deviceClock = DateTime.now);
    final seen = <DateTime>[];
    var time = DateTime(2026, 11, 15, 10, 30, 20);
    deviceClock = () => time;
    await tester.pumpMono(
      NowBuilder(
        builder: (context, now) {
          seen.add(now);
          return const SizedBox();
        },
      ),
      settle: false,
    );
    time = DateTime(2026, 11, 15, 10, 31);
    await tester.pump(const Duration(seconds: 39));
    expect(seen, hasLength(1));
    await tester.pump(const Duration(seconds: 1));
    expect(seen.last, time);
    time = DateTime(2026, 11, 15, 12);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(seen.last, time);
  });

  testWidgets('a time of the app does not change', (tester) async {
    final given = DateTime(2026, 11, 15, 10, 30);
    late DateTime seen;
    await tester.pumpMono(
      NowBuilder(
        now: given,
        builder: (context, now) {
          seen = now;
          return const SizedBox();
        },
      ),
    );
    await tester.pump(const Duration(minutes: 3));
    expect(seen, given);
  });

  testWidgets('the clock of the app gives the time, also at each full minute', (tester) async {
    var time = DateTime(2026, 11, 15, 10, 30, 20);
    late DateTime seen;
    await tester.pumpMono(
      NowBuilder(
        clock: () => time,
        builder: (context, now) {
          seen = now;
          return const SizedBox();
        },
      ),
      settle: false,
    );
    expect(seen, time);
    time = DateTime(2026, 11, 15, 10, 31);
    await tester.pump(const Duration(seconds: 40));
    expect(seen, time);
  });
}

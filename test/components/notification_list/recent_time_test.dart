import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/mono_tester.dart';

class _French extends MonoLocalizations {
  const _French();

  @override
  String notificationListMinutesAgo(String count, int amount) => 'il y a $count min';
}

void main() {
  testWidgets('notification-list/recent-time: tells how long ago the change occurred', (tester) async {
    late BuildContext context;
    await tester.pumpMono(
      Builder(
        builder: (inner) {
          context = inner;
          return const SizedBox();
        },
      ),
    );
    final now = DateTime(2026, 11, 15, 10, 30);
    String text(DateTime time, {bool dayOnly = false, DateTime? at}) =>
        formatMonoRecentTime(context, time, dayOnly: dayOnly, now: at ?? now);

    expect(text(DateTime(2026, 11, 15, 10, 29, 1)), 'Now');
    expect(text(DateTime(2026, 11, 15, 10, 29)), '1 minute ago');
    expect(text(DateTime(2026, 11, 15, 10, 25)), '5 minutes ago');
    expect(text(DateTime(2026, 11, 15, 9, 30, 1)), '59 minutes ago');
    expect(text(DateTime(2026, 11, 15, 9, 30)), '1 hour ago');
    expect(text(DateTime(2026, 11, 15, 0, 5)), '10 hours ago');
    expect(text(DateTime(2026, 11, 14, 23, 59)), 'Yesterday');
    expect(text(DateTime(2026, 11, 13, 23)), '2 days ago');
    expect(text(DateTime(2026, 11, 9)), '6 days ago');
    expect(text(DateTime(2026, 11, 8, 23)), 'Nov 8');
    expect(text(DateTime(2025, 12, 28)), 'Dec 28, 2025');
    // Less than one hour before is also yesterday at midnight, and it shows the minutes.
    expect(text(DateTime(2026, 11, 14, 23, 50), at: DateTime(2026, 11, 15, 0, 10)), '20 minutes ago');
    // Two clocks can differ.
    expect(text(DateTime(2026, 11, 15, 10, 45)), 'Now');
    expect(text(DateTime(2026, 11, 15, 12)), 'Nov 15');
    expect(text(DateTime(2027, 1, 2)), 'Jan 2, 2027');
    // A time that has only a day never shows minutes or hours.
    expect(text(DateTime(2026, 11, 15), dayOnly: true), 'Today');
    expect(text(DateTime(2026, 11, 14), dayOnly: true), 'Yesterday');
    expect(text(DateTime.utc(2026, 11, 10), dayOnly: true), '5 days ago');
    expect(text(DateTime(2026, 11, 1), dayOnly: true), 'Nov 1');
    // The time zone is the one of the user.
    expect(text(DateTime(2026, 11, 15, 10, 25).toUtc()), '5 minutes ago');
  });

  testWidgets('notification-list/recent-time: the app can replace the words, and the digits are those of the user', (
    tester,
  ) async {
    late BuildContext context;
    final now = DateTime(2026, 11, 15, 10, 30);
    await tester.pumpMono(
      MonoWords(
        words: const _French(),
        child: Builder(
          builder: (inner) {
            context = inner;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(formatMonoRecentTime(context, now.subtract(const Duration(minutes: 5)), now: now), 'il y a 5 min');
    expect(
      formatMonoRecentTime(context, DateTime(2026, 11, 1), now: now, locale: const Locale('ar', 'EG')),
      contains('\u0661'),
    );
  });
}

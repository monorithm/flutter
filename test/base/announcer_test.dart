import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/announcer.dart';

import '../common/mono_tester.dart';

/// Tells its label when it changes, as a component does it.
class _Status extends StatefulWidget {
  const _Status(this.label);

  final String label;

  @override
  State<_Status> createState() => _StatusState();
}

class _StatusState extends State<_Status> {
  @override
  void didUpdateWidget(_Status old) {
    super.didUpdateWidget(old);
    if (old.label != widget.label) announce(context, widget.label);
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  const second = Duration(milliseconds: 1000);

  /// The text of the live region.
  String region(WidgetTester tester) => tester
      .widgetList<Semantics>(find.descendant(of: find.byType(AnnouncerHost), matching: find.byType(Semantics)))
      .firstWhere((semantics) => semantics.properties.liveRegion ?? false)
      .properties
      .label!;

  Future<BuildContext> start(WidgetTester tester) async {
    await tester.pumpMono(const SizedBox(key: ValueKey('here')));
    return tester.element(find.byKey(const ValueKey('here')));
  }

  testWidgets('announcer/queue: each message shows for one second, then the region is empty', (tester) async {
    final context = await start(tester);
    announce(context, 'One');
    announce(context, 'Two');
    announce(context, 'One');
    announce(context, '');
    await tester.pump();
    expect(region(tester), 'One');
    await tester.pump(second);
    expect(region(tester), 'Two', reason: 'A message that shows now does not come again');
    await tester.pump(second);
    expect(region(tester), '');
    announce(context, 'One');
    await tester.pump();
    expect(region(tester), 'One', reason: 'After the end, the same message is a new one');
    await tester.pump(second);
  });

  testWidgets('announcer/limit: three messages wait, and the oldest one goes away', (tester) async {
    final context = await start(tester);
    for (final message in ['0', '1', '2', '3', '4']) {
      announce(context, message);
    }
    final told = <String>[];
    for (var i = 0; i < 5; i++) {
      await tester.pump();
      told.add(region(tester));
      await tester.pump(second);
    }
    expect(told, ['0', '2', '3', '4', '']);
  });

  testWidgets('announcer/build: a component can tell a message while it builds', (tester) async {
    await tester.pumpMono(const _Status('Loading'));
    await tester.pumpMono(const _Status('Ready'), settle: false);
    expect(tester.takeException(), isNull);
    await tester.pump();
    expect(region(tester), 'Ready');
    await tester.pump(second);
  });

  testWidgets('announcer/assertive: on Android, the message comes before the queue', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    late BuildContext context;
    await tester.pumpMono(
      Builder(
        builder: (inner) {
          context = inner;
          return const SizedBox();
        },
      ),
      builder: (context, page) => MediaQuery(
        data: MediaQuery.of(context).copyWith(supportsAnnounce: false),
        child: AnnouncerHost(child: page!),
      ),
    );
    announce(context, 'One');
    announce(context, 'Two');
    announce(context, 'Error', assertive: true);
    await tester.pump();
    expect(
      tester.widgetList<Semantics>(find.byType(Semantics)).map((each) => each.properties.label),
      contains('Error'),
    );
    await tester.pump(second);
    expect(
      tester.widgetList<Semantics>(find.byType(Semantics)).map((each) => each.properties.label),
      isNot(contains('Two')),
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('announcer/end: a message for a part that went away does nothing', (tester) async {
    final context = await start(tester);
    announce(context, 'One');
    await tester.pumpWidget(const SizedBox());
    announce(context, 'Two');
    expect(tester.takeException(), isNull);
  });
}

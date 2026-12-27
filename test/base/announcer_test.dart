import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/announcer.dart';

import '../common/mono_tester.dart';
import 'announcements.dart';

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
    announce(context, 'One');
    announce(context, 'Two');
    announce(context, 'Two');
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

  /// What the region tells until it is empty.
  Future<List<String>> toEnd(WidgetTester tester) async {
    final told = <String>[];
    for (;;) {
      await tester.pump();
      if (region(tester).isEmpty) return told;
      told.add(region(tester));
      await tester.pump(second);
    }
  }

  testWidgets('announcer/source: each message of a different source comes', (tester) async {
    final context = await start(tester);
    for (var i = 0; i < 6; i++) {
      announce(context, '$i', source: i);
    }
    expect(await toEnd(tester), ['0', '1', '2', '3', '4', '5']);
  });

  testWidgets('announcer/limit: three messages of one source wait, and its oldest one goes away', (tester) async {
    final context = await start(tester);
    announce(context, '0');
    announce(context, 'Saved', source: 'a different one');
    for (final message in ['1', '2', '3', '4']) {
      announce(context, message);
    }
    expect(await toEnd(tester), ['0', 'Saved', '2', '3', '4']);
  });

  testWidgets('announcer/last: the last message of a component is its state now', (tester) async {
    final context = await start(tester);
    for (final message in ['Bold on', 'Bold off', 'Bold on', 'Bold off', 'Bold on']) {
      announce(context, message);
    }
    expect((await toEnd(tester)).last, 'Bold on');
  });

  testWidgets('announcer/language: a part of a message has its own voice, and the next message has none', (
    tester,
  ) async {
    final context = await start(tester);
    announce(context, 'Deutsch, German', part: 'Deutsch', locale: const Locale('de'));
    // The same text again is the same message.
    announce(context, 'Deutsch, German');
    announce(context, 'Saved');
    final told = <(String, List<String>)>[];
    for (var i = 0; i < 3; i++) {
      await tester.pump();
      final message = messagesNow(tester).single;
      told.add((message.string, voicesOf(message)));
      await tester.pump(second);
    }
    expect('$told', '[(Deutsch, German, [Deutsch de]), (Saved, []), (, [])]');
  });

  testWidgets('announcer/build: a component can tell a message while it builds', (tester) async {
    await tester.pumpMono(const _Status('Loading'));
    await tester.pumpMono(const _Status('Ready'), settle: false);
    expect(tester.takeException(), isNull);
    await tester.pump();
    expect(region(tester), 'Ready');
    await tester.pump(second);
  });

  testWidgets('announcer/assertive: on Android, an error waits only for the message now and for older errors', (
    tester,
  ) async {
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
    String label() => tester
        .widgetList<Semantics>(find.descendant(of: find.byType(AnnouncerHost).last, matching: find.byType(Semantics)))
        .firstWhere((semantics) => semantics.properties.liveRegion ?? false)
        .properties
        .label!;
    announce(context, 'One', source: 1);
    announce(context, 'Two', source: 2);
    announce(context, 'Error', source: 3, assertive: true);
    announce(context, 'A second error', source: 4, assertive: true);
    announce(context, 'Two', source: 5, assertive: true);
    announce(context, 'Saved', source: 4);
    final told = <String>[];
    for (var i = 0; i < 6; i++) {
      await tester.pump();
      told.add(label());
      await tester.pump(second);
    }
    expect(told, ['One', 'Error', 'A second error', 'Two', 'Saved', '']);
  });

  testWidgets('announcer/end: a message for a part that went away does nothing', (tester) async {
    final context = await start(tester);
    announce(context, 'One');
    await tester.pumpWidget(const SizedBox());
    announce(context, 'Two');
    expect(tester.takeException(), isNull);
  });
}

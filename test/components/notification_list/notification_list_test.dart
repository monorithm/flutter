import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/list_motion.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/skeleton.dart';
import 'package:monorithm_ui/src/components/notification_list/notification_row.dart';

import '../../common/common_tests.dart';
import 'samples.dart';

// n/a notification-list/authorization: the app decides which notifications it gives. The documentation tells the rule.
// n/a notification-list/lock-screen: the push service of the app writes the notification of the lock screen.
// n/a notification-list/tv: the package is for phones, tablets, and desktops.
// n/a notification-list/car: the package is for phones, tablets, and desktops.
// n/a notification-list/watch: the package is for phones, tablets, and desktops.
// n/a notification-list/xr: the package is for phones, tablets, and desktops.

const _pointer = Around(size: Windows.desktop, density: MonoDensity.pointer);

/// On a phone, the text directly before a group has the name of the group.
const _computer = TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows});

void main() {
  SampleState app(WidgetTester tester) => tester.state(find.byType(Sample));
  Finder row(String title) => find.ancestor(of: find.text(title), matching: find.byType(NotificationRow));
  // A segment also has its text in the other weight, thus its width does not change.
  Finder segment(String label) => find.text(label).first;
  double top(WidgetTester tester, String title) => tester.getTopLeft(row(title)).dy;
  double opacityOf(WidgetTester tester, String title) => tester
      .widgetList<Opacity>(find.ancestor(of: find.text(title), matching: find.byType(Opacity)))
      .fold(1, (all, one) => all * one.opacity);
  ScrollPosition scrollOf(WidgetTester tester) =>
      Scrollable.of(tester.element(find.byType(NotificationRow).first)).position;

  final samples = <String, WidgetBuilder>{
    'the list': (_) => Sample(start: three),
    'no notification': (_) => const Sample(start: []),
    'the first list loads': (_) => const Sample(start: null),
    'long texts': (_) => Sample(
      title: 'Notifications of the project of the team',
      start: groups([
        item(
          1,
          unread: true,
          title: 'New comment on the plan for the next quarter, on the page about the budget',
          text: 'The first table shows the old numbers. Can you change them before the meeting on Monday?',
        ),
      ]),
    ),
  };
  sizeTests('notification-list', samples);
  targetTests('notification-list', samples);
  contrastTests('notification-list', samples);

  testWidgets(
    'notification-list/role: the notifications of a group are a list of buttons with its name',
    variant: _computer,
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(Sample(start: three));
      final lists = <String, List<String>>{};
      bool look(SemanticsNode node) {
        if (node.role == SemanticsRole.list) {
          final items = lists[node.label] = <String>[];
          node.visitChildren((child) {
            expect(child.role, SemanticsRole.listItem);
            child.visitChildren((button) {
              final data = button.getSemanticsData();
              expect(data.flagsCollection.isButton, isTrue);
              items.add(data.label);
              return true;
            });
            return true;
          });
        }
        node.visitChildren(look);
        return true;
      }

      look(tester.getSemantics(find.byType(ListMotion)));
      expect(lists.keys, ['Today', 'Earlier']);
      expect(lists['Today'], hasLength(2));
      expect(tester.semanticsOf(find.text('Today')).flagsCollection.isHeader, isTrue);
      expect(tester.semanticsOf(find.text('Notifications')).headingLevel, 2);
      expect(tester.semanticsOf(find.text('Today')).headingLevel, 3);
      semantics.dispose();
    },
  );

  testWidgets('notification-list/groups: below a title of level 6, each other title also has the level 6', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final list in [three, const <MonoNotificationGroup>[]]) {
      await tester.pumpMono(MonoNotificationList(groups: list, onOpen: (_) {}, headingLevel: 6, clock: () => now));
      expect(tester.takeException(), isNull);
      for (final title in ['Notifications', list.isEmpty ? 'No notifications' : 'Today']) {
        expect(tester.semanticsOf(find.text(title)).headingLevel, 6, reason: title);
      }
    }
    for (final level in [0, 7]) {
      expect(() => MonoNotificationList(groups: three, onOpen: (_) {}, headingLevel: level), throwsAssertionError);
    }
    semantics.dispose();
  });

  testWidgets('notification-list/item-name: the name has the texts that show, with a pause after each one', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpMono(Sample(start: three));
    expect(
      tester.semanticsOf(find.text('The payment did not go through')).label,
      'Unread, The payment did not go through, The bank refused the card. 6 minutes ago',
    );
    expect(
      tester.semanticsOf(find.text('A person shared a list with you')).label,
      'Unread, A person shared a list with you, You can edit the list, 40 minutes ago',
    );
    expect(tester.semanticsOf(find.text('The report is ready')).label, 'The report is ready, Yesterday');
    semantics.dispose();
  });

  testWidgets('notification-list/mark-all: the action is disabled with its cause when each one is read', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final moments = await tester.pumpMono(Sample(start: three));
    await tester.tap(find.text('Mark all as read'));
    await tester.pump();
    expect(unread(app(tester).list!), 0);
    final action = tester.semanticsOf(find.text('Mark all as read'));
    expect(action.flagsCollection.isEnabled, Tristate.isFalse);
    expect(action.hint, 'You read all your notifications');
    moments.clear();
    await tester.tap(find.text('Mark all as read'));
    expect(moments, isEmpty);
    await tester.pumpMono(const Sample(start: null, key: ValueKey('loads')), settle: false);
    expect(tester.semanticsOf(find.text('Mark all as read')).hint, 'Loading notifications');
    semantics.dispose();
  });

  testWidgets('notification-list/filter: an opened notification stays until the filter changes', (tester) async {
    final filters = <MonoNotificationFilter>[];
    await tester.pumpMono(Sample(start: three, onFilter: filters.add));
    await tester.tap(segment('Unread 2'));
    await tester.pumpAndSettle();
    expect(filters, [MonoNotificationFilter.unread]);
    expect(row('The report is ready'), findsNothing);
    await tester.tap(row('The payment did not go through'));
    await tester.pumpAndSettle();
    expect(segment('Unread 1'), findsOneWidget);
    expect(row('The payment did not go through'), findsOneWidget);
    await tester.tap(segment('All'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationRow), findsNWidgets(3));
    await tester.tap(segment('Unread 1'));
    await tester.pumpAndSettle();
    expect(row('The payment did not go through'), findsNothing);
    expect(row('A person shared a list with you'), findsOneWidget);
  });

  testWidgets('notification-list/groups: a group with no notification does not show', (tester) async {
    await tester.pumpMono(Sample(start: groups([], [item(1)])));
    expect(find.text('Today'), findsNothing);
    expect(find.text('Earlier'), findsOneWidget);
  });

  testWidgets('notification-list/item: has an icon with a tone, a title, a text, and the time', (tester) async {
    await tester.pumpMono(Sample(start: three));
    final mono = tester.monoAt(find.byType(Sample));
    Color circle(String title) =>
        (tester
                    .widgetList<DecoratedBox>(find.descendant(of: row(title), matching: find.byType(DecoratedBox)))
                    .first
                    .decoration
                as BoxDecoration)
            .color!;
    expect(circle('The payment did not go through'), isSameColorAs(mono.color.dangerSoft));
    expect(circle('The report is ready'), isSameColorAs(mono.color.warningSoft));
    expect(circle('A person shared a list with you'), isSameColorAs(mono.color.selected));
    expect(find.descendant(of: row('The report is ready'), matching: find.byType(MonoIcon)), findsOneWidget);
    expect(find.text('The bank refused the card.'), findsOneWidget);
  });

  testWidgets('notification-list/time: the app can give its own text, and else it is a recent time', (tester) async {
    await tester.pumpMono(
      Sample(
        start: groups([
          MonoNotification(id: 'a', title: 'A', time: now, timeText: '10:24'),
          MonoNotification(id: 'b', title: 'B', time: DateTime(2026, 11, 15), dayOnly: true),
        ]),
      ),
    );
    expect(find.text('10:24'), findsOneWidget);
    expect(find.descendant(of: row('B'), matching: find.text('Today')), findsOneWidget);
  });

  testWidgets('notification-list/unread: has a dot and a title in medium weight', (tester) async {
    await tester.pumpMono(Sample(start: three));
    final mono = tester.monoAt(find.byType(Sample));
    TextStyle style(String text) => tester
        .renderObject<RenderParagraph>(find.descendant(of: find.text(text), matching: find.byType(RichText)).first)
        .text
        .style!;
    expect(style('The payment did not go through').fontWeight, mono.fontWeight.strong);
    expect(style('The report is ready').fontWeight, mono.fontWeight.regular);
    Finder dot(String title) => find.descendant(
      of: row(title),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color == mono.color.accent,
      ),
    );
    expect(tester.getSize(dot('The payment did not go through')), const Size(8, 8));
    expect(dot('The report is ready'), findsNothing);
  });

  testWidgets('notification-list/unread: the dot stays at the first line of the title in each text size', (
    tester,
  ) async {
    const title = 'New comment on the plan for the next quarter, on the page about the budget';
    Future<(double, double)> places(Around around) async {
      await tester.pumpMono(
        SingleChildScrollView(
          child: Sample(
            start: groups([item(1, unread: true, title: title, text: 'Can you change it?')]),
          ),
        ),
        around: around,
      );
      final reason = '$around';
      expect(tester.takeException(), isNull, reason: reason);
      final frame = find.byType(NotificationFrame);
      final mono = tester.monoAt(frame);
      final dot = find.descendant(
        of: frame,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color == mono.color.accent,
        ),
      );
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(title), matching: find.byType(RichText)),
      );
      final letters = text.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 3)).first.toRect();
      final rect = tester.getRect(dot);
      expect(rect.size, const Size(8, 8), reason: reason);
      return (
        rect.top - tester.getRect(frame).top - 10,
        rect.center.dy - letters.shift(text.localToGlobal(Offset.zero)).center.dy,
      );
    }

    for (final density in MonoDensity.values) {
      for (final direction in TextDirection.values) {
        final (top, _) = await places(Around(density: density, direction: direction));
        expect(top, 6, reason: 'The place of the design with the usual text size');
        for (final textSize in [0.85, 1.0, 1.3, 1.6, 2.0]) {
          final (_, distance) = await places(Around(density: density, direction: direction, textSize: textSize));
          // The design puts the dot 1 px above the center for touch, and Flutter rounds the height of a line.
          expect(distance, closeTo(0, 1.5), reason: '${density.name}, ${direction.name}, text $textSize');
        }
      }
    }
    tester.useTextOptions();
    for (final textSize in [1.0, 2.0]) {
      final (_, distance) = await places(Around(textSize: textSize));
      expect(distance, closeTo(0, 1.1), reason: 'Higher lines, text $textSize');
    }
  });

  fingerAndMouse('notification-list/open-item: tells the app which one, and the app marks it as read', (
    tester,
    press,
  ) async {
    final opened = <String>[];
    final moments = await tester.pumpMono(Sample(start: three, onOpen: (item) => opened.add(item.id)));
    await press(row('A person shared a list with you'));
    await tester.pumpAndSettle();
    expect(opened, ['share']);
    expect(segment('Unread 1'), findsOneWidget);
    expect(moments, const [MonoMomentEvent(MonoMoment.press, source: 'notification-list')]);
  });

  testWidgets('notification-list/one-event: two events with the same id show as one notification', (tester) async {
    await tester.pumpMono(Sample(start: groups([item(1, unread: true)], [item(1, unread: true), item(2)])));
    expect(find.byType(NotificationRow), findsNWidgets(2));
    expect(segment('Unread 1'), findsOneWidget);
  });

  group('an arrival', () {
    Future<List<String>> listen(WidgetTester tester, VoidCallback change) async {
      change();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      final told = tester.spoken().where((text) => text.contains('ew notification')).toList();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      return told;
    }

    testWidgets('notification-list/arrival: a polite live region tells its title, one time', (tester) async {
      final semantics = tester.ensureSemantics();
      final moments = await tester.pumpMono(const Sample(start: null, height: 500), settle: false);
      expect(await listen(tester, () => app(tester).set(groups([item(101, unread: true)]))), isEmpty);
      expect(moments, isEmpty);
      expect(await listen(tester, () => app(tester).set(groups([item(102, unread: true), item(101, unread: true)]))), [
        'New notification: Notification 102',
      ]);
      expect(moments, const [MonoMomentEvent(MonoMoment.notify, source: 'notification-list')]);
      // The same event again.
      expect(
        await listen(tester, () => app(tester).set(groups([item(102, unread: true), item(101)], [item(102)]))),
        isEmpty,
      );
      semantics.dispose();
    });

    testWidgets('notification-list/arrival-many: tells only their number', (tester) async {
      final semantics = tester.ensureSemantics();
      final moments = await tester.pumpMono(Sample(start: groups([item(1)]), height: 500));
      expect(
        await listen(
          tester,
          () => app(tester).set(groups([item(203, unread: true), item(202, unread: true), item(1)])),
        ),
        ['2 new notifications'],
      );
      expect(moments, hasLength(1));
      semantics.dispose();
    });

    testWidgets('notification-list/arrival-older: tells nothing about older ones at the end', (tester) async {
      final semantics = tester.ensureSemantics();
      MonoNotification day(int n) =>
          MonoNotification(id: 'day$n', title: 'Day $n', time: DateTime(2026, 11, 10), dayOnly: true, unread: true);
      final moments = await tester.pumpMono(Sample(start: groups([day(1)]), height: 500));
      expect(await listen(tester, () => app(tester).set(groups([day(1), day(2), day(3)]))), isEmpty);
      expect(moments, isEmpty);
      expect(await listen(tester, () => app(tester).set(groups([day(4), day(1), day(2), day(3)]))), hasLength(1));
      semantics.dispose();
    });

    testWidgets('notification-list/moment-notify: a read notification emits no moment', (tester) async {
      final moments = await tester.pumpMono(Sample(start: groups([item(1)]), height: 500));
      app(tester).set(groups([item(301), item(1)]));
      await tester.pumpAndSettle();
      expect(moments, isEmpty);
    });

    testWidgets('notification-list/arrival: a bell and a list on one page tell it one time', (tester) async {
      final semantics = tester.ensureSemantics();
      final list = ValueNotifier(groups([item(1)]));
      addTearDown(list.dispose);
      final moments = await tester.pumpMono(
        ValueListenableBuilder(
          valueListenable: list,
          builder: (context, value, _) => Column(
            children: [
              MonoNotificationBell(groups: value, onOpen: (_) {}, clock: () => now),
              Expanded(
                child: MonoNotificationList(groups: value, onOpen: (_) {}, clock: () => now),
              ),
            ],
          ),
        ),
      );
      expect(await listen(tester, () => list.value = groups([item(401, unread: true), item(1)])), hasLength(1));
      expect(moments, hasLength(1));
      semantics.dispose();
    });

    testWidgets('notification-list/arrival: a different user can get a notification with the same id', (tester) async {
      final semantics = tester.ensureSemantics();
      for (final user in ['first', 'second', 'third']) {
        // The second user comes in the same frame, and the third one after a page with no list.
        if (user == 'third') await tester.pumpMono(const SizedBox());
        final moments = await tester.pumpMono(Sample(start: groups([item(1)]), height: 500, key: ValueKey(user)));
        expect(await listen(tester, () => app(tester).set(groups([item(2, unread: true), item(1)]))), [
          'New notification: Notification 2',
        ], reason: user);
        expect(moments, hasLength(1), reason: user);
      }
      semantics.dispose();
    });

    testWidgets('notification-list/arrival: after null, the next list is the first one of a different user', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final moments = await tester.pumpMono(Sample(start: groups([item(1)]), height: 500));
      expect(await listen(tester, () => app(tester).set(groups([item(5, unread: true), item(1)]))), [
        'New notification: Notification 5',
      ]);
      app(tester).set(null);
      await tester.pump(const Duration(seconds: 1));
      expect(await listen(tester, () => app(tester).set(groups([item(2, unread: true), item(1)]))), isEmpty);
      expect(
        await listen(tester, () => app(tester).set(groups([item(5, unread: true), item(2, unread: true), item(1)]))),
        ['New notification: Notification 5'],
      );
      expect(moments, hasLength(2));
      semantics.dispose();
    });

    testWidgets('notification-list/arrival: the bell knows what a list told, also when the list is gone', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      Future<void> show({required bool hasList}) => tester.pumpMono(
        Column(
          children: [
            Sample(key: const ValueKey('bell'), bell: true, start: groups([item(1)])),
            if (hasList)
              Expanded(
                child: Sample(key: const ValueKey('list'), start: groups([item(1)])),
              ),
          ],
        ),
      );
      Future<List<String>> arrive(String place) => listen(
        tester,
        () => tester.state<SampleState>(find.byKey(ValueKey(place))).set(groups([item(2, unread: true), item(1)])),
      );
      await show(hasList: true);
      expect(await arrive('list'), hasLength(1));
      await show(hasList: false);
      expect(await arrive('bell'), isEmpty);
      // A list that opens later also asks the bell.
      await show(hasList: true);
      expect(await arrive('list'), isEmpty);
      semantics.dispose();
    });

    testWidgets('notification-list/arrival: it is told while a dialog is open', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(Sample(start: groups([item(1)]), height: 500));
      showMonoDialog(
        context: tester.element(find.byType(NotificationRow)),
        title: 'Delete this file?',
        description: 'The file goes to the trash.',
        confirmLabel: 'Delete',
        cancelLabel: 'Keep',
      ).ignore();
      await tester.pumpAndSettle();
      expect(await listen(tester, () => app(tester).set(groups([item(501, unread: true), item(1)]))), hasLength(1));
      semantics.dispose();
    });
  });

  testWidgets('notification-list/empty: tells the cause in each of the three states', (tester) async {
    await tester.pumpMono(const Sample(start: [], key: ValueKey(1)));
    expect(find.text('No notifications'), findsOneWidget);
    expect(find.text('New notifications show here.'), findsOneWidget);
    await tester.tap(segment('Unread'));
    await tester.pumpAndSettle();
    expect(find.text('You read all your notifications'), findsOneWidget);
    await tester.pumpMono(Sample(start: groups([item(1)]), unreadCount: 4, key: const ValueKey(2)));
    await tester.tap(segment('Unread 4'));
    await tester.pumpAndSettle();
    expect(find.text('The unread notifications are not in this list'), findsOneWidget);
  });

  testWidgets('notification-list/loading: shows the shapes and tells that it loads', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpMono(const Sample(start: null), settle: false);
    expect(find.byType(SkeletonShape), findsNWidgets(9));
    expect(tester.semanticsOf(find.byType(SkeletonRegion)).label, 'Loading notifications');
    semantics.dispose();
  });

  testWidgets('notification-list/loading: the shapes of a notification look like two lines of text', (tester) async {
    for (final density in MonoDensity.values) {
      for (final textSize in [1.0, 2.0]) {
        await tester.pumpMono(
          const Sample(start: null),
          around: Around(density: density, textSize: textSize),
          settle: false,
        );
        await tester.pump(const Duration(milliseconds: 100));
        final frame = find.byType(NotificationFrame).first;
        final mono = tester.monoAt(frame);
        // The paint of a shape is what the user sees.
        final shapes = find.descendant(of: frame, matching: find.byType(CustomPaint));
        final (title, text) = (tester.getRect(shapes.at(1)), tester.getRect(shapes.at(2)));
        final reason = '${density.name}, text $textSize';
        expect(title.height, mono.fontSize.body * textSize, reason: reason);
        expect(text.height, mono.fontSize.small * textSize, reason: reason);
        expect(text.top - title.bottom, greaterThanOrEqualTo(6), reason: reason);
        // Each shape is at the center of its line, and the row keeps the height of the two lines.
        final (first, second) = (
          mono.metrics(MonoTextSize.body).lineHeight * textSize,
          mono.metrics(MonoTextSize.small).lineHeight * textSize,
        );
        final box = tester.getRect(frame);
        expect(title.center.dy - box.top, closeTo(10 + first / 2, 0.01), reason: reason);
        expect(text.center.dy - box.top, closeTo(10 + first + 2 + second / 2, 0.01), reason: reason);
        expect(box.height, closeTo(20 + first + 2 + second, 0.01), reason: reason);
      }
    }
  });

  testWidgets('notification-list/wrap: a long title and a long text go to more lines', (tester) async {
    await tester.pumpMono(
      Builder(builder: samples['long texts']!),
      around: const Around(size: Windows.phone),
    );
    for (final paragraph in tester.renderObjectList<RenderParagraph>(
      find.descendant(of: find.byType(NotificationRow), matching: find.byType(RichText)),
    )) {
      expect(paragraph.didExceedMaxLines, isFalse);
    }
    expect(tester.getSize(find.byType(NotificationRow)).height, greaterThan(120));
  });

  testWidgets('notification-list/scroll: the notifications scroll below the header and the filter', (tester) async {
    final many = groups([for (var n = 90; n > 0; n--) item(n)]);
    await tester.pumpMono(Sample(start: many, height: 420));
    final title = tester.getTopLeft(find.text('Notifications'));
    await tester.drag(row('Notification 88'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(scrollOf(tester).pixels, greaterThan(200));
    expect(tester.getTopLeft(find.text('Notifications')), title);
    final area = find.byType(SingleChildScrollView).last;
    expect(tester.getRect(area).bottom, tester.getRect(find.byType(Sample)).bottom);
    // The list builds more notifications when the user comes near the end.
    expect(find.byType(NotificationRow).evaluate().length, lessThan(90));
    for (var drags = 0; drags < 12; drags++) {
      await tester.drag(area, const Offset(0, -900), warnIfMissed: false);
      await tester.pumpAndSettle();
    }
    expect(row('Notification 1'), findsOneWidget);
  });

  group('notification-list/scroll: in a low space, all parts scroll together:', () {
    final many = groups([for (var n = 90; n > 0; n--) item(n)]);
    ScrollPosition all(WidgetTester tester) => tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    String firstRow(WidgetTester tester, double top) => tester
        .widgetList<NotificationRow>(find.byType(NotificationRow))
        .firstWhere((widget) => tester.getRect(find.byWidget(widget)).bottom > top + 1)
        .item
        .title;

    testWidgets('a long list builds a part of its notifications', (tester) async {
      await tester.pumpMono(Sample(start: many, height: 200));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationRow), findsNWidgets(40));
      final view = tester.getRect(find.byType(Sample));
      for (var drags = 0; drags < 12; drags++) {
        await tester.dragFrom(view.center, const Offset(0, -900));
        await tester.pumpAndSettle();
        if (drags == 1) expect(find.byType(NotificationRow).evaluate().length, lessThan(90));
      }
      expect(tester.getRect(row('Notification 1')).bottom, moreOrLessEquals(view.bottom - 8, epsilon: 1));
    });

    testWidgets('the notifications that the user reads keep their place', (tester) async {
      await tester.pumpMono(Sample(start: groups([for (var n = 20; n > 0; n--) item(n)]), height: 200));
      all(tester).jumpTo(600);
      await tester.pump();
      final title = firstRow(tester, tester.getRect(find.byType(Sample)).top);
      final before = top(tester, title);
      app(tester).set(groups([for (var n = 25; n > 0; n--) item(n)]));
      await tester.pump();
      expect(top(tester, title), before);
      await tester.pumpAndSettle();
      expect(top(tester, title), before);
      app(tester).set(
        groups([
          for (var n = 20; n > 0; n--)
            if (n != 19) item(n),
        ]),
      );
      await tester.pumpAndSettle();
      expect(top(tester, title), before);
      // The first one that shows gets a second line.
      final height = tester.getSize(row(title)).height;
      app(tester).set(
        groups([
          for (var n = 20; n > 0; n--)
            if (n != 19) item(n, text: title.endsWith(' $n') ? 'A new text' : null),
        ]),
      );
      await tester.pumpAndSettle();
      expect((top(tester, title), tester.getSize(row(title)).height > height), (before, true));
      // At the start, a new one opens its room below the filter.
      all(tester).jumpTo(0);
      await tester.pump();
      final first = top(tester, 'Notification 20');
      app(tester).set(groups([for (var n = 21; n > 0; n--) item(n)]));
      await tester.pumpAndSettle();
      expect((all(tester).pixels, top(tester, 'Notification 21')), (0, first));
    });

    testWidgets('the wheel and Page Down also scroll them', (tester) async {
      await tester.pumpMono(Sample(start: many, height: 160), around: _pointer);
      await tester.sendEventToBinding(
        PointerScrollEvent(position: tester.getCenter(row('Notification 90')), scrollDelta: const Offset(0, 50)),
      );
      await tester.pumpAndSettle();
      expect(all(tester).pixels, 50);
      Focus.of(tester.element(find.text('Notification 90'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(all(tester).pixels, greaterThan(150));
    });

    testWidgets('a change of the height keeps the filter, the focus, and the place', (tester) async {
      final unread = groups([for (var n = 60; n > 0; n--) item(n, unread: n.isEven)]);
      await tester.pumpMono(Sample(start: unread, height: 500), around: _pointer);
      await tester.tap(find.textContaining('Unread').first, warnIfMissed: false);
      await tester.pumpAndSettle();
      scrollOf(tester).jumpTo(700);
      await tester.pumpAndSettle();
      final area = tester.getRect(find.byType(SingleChildScrollView).last).top;
      final title = firstRow(tester, area);
      final below = top(tester, title) - area;
      final focus = Focus.of(tester.element(find.text(title)))..requestFocus();
      await tester.pump();
      for (var turns = 0; turns < 2; turns++) {
        await tester.pumpMono(Sample(start: unread, height: 160), around: _pointer);
        await tester.pumpAndSettle();
        expect(top(tester, title) - tester.getRect(find.byType(Sample)).top, moreOrLessEquals(below));
        await tester.pumpMono(Sample(start: unread, height: 500), around: _pointer);
        await tester.pumpAndSettle();
        expect(top(tester, title), moreOrLessEquals(area + below));
      }
      expect(focus.hasPrimaryFocus, isTrue);
      expect(row('Notification 59'), findsNothing);
    });

    testWidgets('the parts follow a new height also when the app does not build the list again', (tester) async {
      final height = ValueNotifier<double>(160);
      addTearDown(height.dispose);
      await tester.pumpMono(
        ValueListenableBuilder(
          valueListenable: height,
          builder: (context, height, list) => SizedBox(height: height, child: list),
          child: Sample(start: many),
        ),
      );
      for (final (next, isLow) in const [(160.0, true), (500.0, false), (160.0, true), (500.0, false)]) {
        height.value = next;
        await tester.pump();
        final end = tester.getRect(find.byType(SingleChildScrollView).last).bottom;
        expect(end > tester.getRect(find.byType(Sample)).bottom, isLow, reason: 'height $next');
      }
    });
  });

  testWidgets('an app around the list gets only the scroll of its notifications', (tester) async {
    for (final height in [500.0, 160.0]) {
      final scrolls = <(int, double)>[];
      final metrics = <(int, double)>[];
      await tester.pumpMono(
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (notification) {
            metrics.add((notification.depth, notification.metrics.maxScrollExtent));
            return false;
          },
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (notification) {
              scrolls.add((notification.depth, notification.metrics.pixels));
              return false;
            },
            child: Sample(start: groups([for (var n = 20; n > 0; n--) item(n)]), height: height, key: ValueKey(height)),
          ),
        ),
      );
      await tester.drag(find.byType(Sample), const Offset(0, -200));
      await tester.pumpAndSettle();
      // The refresh and the scrollbar of an app follow only a scroll view with the depth 0.
      expect(
        {
          for (final (depth, _) in [...scrolls, ...metrics]) depth,
        },
        {0},
      );
      expect(scrolls.last.$2, greaterThan(100));
      expect(metrics.every((one) => one.$2 > 800), isTrue, reason: '$metrics');
    }
  });

  testWidgets('Page Down on an action of the list scrolls the page', (tester) async {
    final page = ScrollController();
    addTearDown(page.dispose);
    await tester.pumpMono(
      SingleChildScrollView(
        controller: page,
        child: Column(
          children: [
            Sample(start: three, height: 400),
            const SizedBox(height: 3000),
          ],
        ),
      ),
      around: _pointer,
      alignment: null,
    );
    await tester.tab();
    expect(Focus.of(tester.element(find.text('Mark all as read'))).hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(page.offset, greaterThan(100));
  });

  testWidgets('lists next to each other can have the same height', (tester) async {
    await tester.pumpMono(
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: Sample(start: three)),
            Expanded(child: Sample(start: groups([item(1)]))),
          ],
        ),
      ),
      around: _pointer,
    );
    expect(tester.takeException(), isNull);
    final [first, second] = [
      for (final list in find.byType(Sample).evaluate()) tester.getRect(find.byWidget(list.widget)),
    ];
    expect(first.bottom, tester.getRect(row('The report is ready')).bottom + 8);
    expect(second.height, first.height);
  });

  testWidgets('notification-list/look: has the sizes of the contract', (tester) async {
    await tester.pumpMono(Sample(start: three));
    final box = tester.getRect(row('The payment did not go through'));
    final circle = tester.getRect(
      find.descendant(of: row('The payment did not go through'), matching: find.byType(DecoratedBox)).first,
    );
    expect(circle.size, const Size(36, 36));
    expect(circle.topLeft - box.topLeft, const Offset(16, 10));
    expect(
      tester.getSize(find.descendant(of: row('The payment did not go through'), matching: find.byType(MonoIcon))),
      const Size(18, 18),
    );
    double end(String title) => tester.getRect(find.text(title)).left;
    expect(end('The payment did not go through'), end('The report is ready'));
    expect(
      tester.getRect(find.text('The report is ready')).right,
      tester.getRect(find.text('A person shared a list with you')).right,
    );
  });

  testWidgets('notification-list/hover: the row, the circle, and the time change', (tester) async {
    await tester.pumpMono(Sample(start: three), around: _pointer);
    const title = 'A person shared a list with you';
    final mono = tester.monoAt(find.byType(Sample));
    Color fill() => tester.widget<ColoredBox>(find.descendant(of: row(title), matching: find.byType(ColoredBox))).color;
    Color circle() =>
        (tester
                    .widget<DecoratedBox>(find.descendant(of: row(title), matching: find.byType(DecoratedBox)).first)
                    .decoration
                as BoxDecoration)
            .color!;
    Color time() => tester
        .renderObject<RenderParagraph>(
          find.descendant(of: find.text('40 minutes ago'), matching: find.byType(RichText)).first,
        )
        .text
        .style!
        .color!;
    expect((fill().a, time()), (0, mono.color.fgMuted));
    final mouse = await tester.hover(find.text(title));
    expect((fill(), circle(), time()), (mono.color.selected, mono.color.pressed, mono.color.fg2));
    await mouse.down(tester.getCenter(find.text(title)));
    await tester.pump(const Duration(milliseconds: 150));
    expect((fill(), circle(), time()), (mono.color.pressed, mono.color.selected, mono.color.fg2));
    await mouse.up();
    await tester.pumpAndSettle();
  });

  testWidgets('notification-list/focus-ring: the ring is inside the edge', (tester) async {
    await tester.pumpMono(Sample(start: three), around: _pointer);
    await tester.tab(times: 3);
    final ring = tester.widget<FocusRing>(
      find.descendant(of: row('The payment did not go through'), matching: find.byType(FocusRing)),
    );
    expect((ring.show, ring.form), (true, FocusRingForm.inside));
  });

  testWidgets('notification-list/density: the text sizes for touch and for pointer', (tester) async {
    double size(String text) => tester
        .renderObject<RenderParagraph>(find.descendant(of: find.text(text), matching: find.byType(RichText)).first)
        .text
        .style!
        .fontSize!;
    for (final (density, sizes) in [
      (MonoDensity.touch, [16, 14, 13]),
      (MonoDensity.pointer, [14, 13, 12]),
    ]) {
      await tester.pumpMono(
        Sample(start: three),
        around: Around(density: density),
      );
      expect([
        for (final text in ['The payment did not go through', 'The bank refused the card.', '6 minutes ago'])
          size(text),
      ], sizes);
    }
  });

  testWidgets('text/user-size: the title of the list takes 60 % of the change of the text size', (tester) async {
    // At 200 %, the title has the size of the body text.
    for (final (textSize, size) in [(1.1, 17 * 1.06), (2.0, 16 * 2.0)]) {
      await tester.pumpMono(
        Sample(start: three, title: 'News'),
        around: Around(textSize: textSize),
      );
      final shown = tester.renderObject<RenderParagraph>(find.text('News'));
      expect(shown.textScaler.scale(shown.text.style!.fontSize!), moreOrLessEquals(size));
    }
  });

  testWidgets('notification-list/keyboard: Tab goes through the actions, the filter, and the notifications', (
    tester,
  ) async {
    final opened = <String>[];
    await tester.pumpMono(
      Sample(start: three, onOpen: (item) => opened.add(item.id)),
      around: _pointer,
    );
    bool has(Finder finder) => Focus.of(tester.element(finder)).hasPrimaryFocus;
    await tester.tab();
    expect(has(find.text('Mark all as read')), isTrue);
    await tester.tab();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'segment');
    await tester.tab();
    expect(has(find.text('The payment did not go through')), isTrue);
    await tester.tab();
    expect(has(find.text('A person shared a list with you')), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(opened, ['share']);
  });

  group('notification-list/focus-stays:', () {
    bool has(WidgetTester tester, Finder finder) => Focus.of(tester.element(finder)).hasPrimaryFocus;
    Finder title(int n) => find.text('Notification $n');

    testWidgets('the focus goes to the next one, to the previous one, or to the filter', (tester) async {
      await tester.pumpMono(Sample(start: groups([item(3), item(2)], [item(1)]), height: 500), around: _pointer);
      Focus.of(tester.element(title(2))).requestFocus();
      await tester.pump();
      app(tester).set(groups([item(3)], [item(1)]));
      await tester.pumpAndSettle();
      expect(has(tester, title(1)), isTrue);
      app(tester).set(groups([item(3)]));
      await tester.pumpAndSettle();
      expect(has(tester, title(3)), isTrue);
      app(tester).set(groups([]));
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'segment');
    });

    testWidgets('it stays on a notification that goes to a different group', (tester) async {
      await tester.pumpMono(Sample(start: groups([item(3), item(2)], [item(1)]), height: 500), around: _pointer);
      Focus.of(tester.element(title(2))).requestFocus();
      await tester.pump();
      app(tester).set(groups([item(4), item(3)], [item(2), item(1)]));
      await tester.pumpAndSettle();
      expect(has(tester, title(2)), isTrue);
    });

    testWidgets('it stays on a notification below 50 new ones', (tester) async {
      await tester.pumpMono(
        Sample(start: groups([for (var n = 5; n > 0; n--) item(n)]), height: 500),
        around: _pointer,
      );
      Focus.of(tester.element(title(3))).requestFocus();
      await tester.pump();
      app(tester).set(groups([for (var n = 55; n > 0; n--) item(n)]));
      await tester.pumpAndSettle();
      expect(has(tester, title(3)), isTrue);
    });

    testWidgets('it stays on Mark all as read', (tester) async {
      await tester.pumpMono(Sample(start: three), around: _pointer);
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(unread(app(tester).list!), 0);
      expect(has(tester, find.text('Mark all as read')), isTrue);
    });

    testWidgets('it stays at the place where the app moved it', (tester) async {
      final other = FocusNode();
      addTearDown(other.dispose);
      await tester.pumpMono(
        Column(
          children: [
            Focus(focusNode: other, child: const Text('Heading')),
            Sample(start: groups([item(3), item(2)]), height: 500),
          ],
        ),
        around: _pointer,
      );
      Focus.of(tester.element(title(2))).requestFocus();
      await tester.pump();
      app(tester).set(groups([item(3)]));
      other.requestFocus();
      await tester.pumpAndSettle();
      expect(other.hasPrimaryFocus, isTrue);
    });
  });

  group('notification-list/phone-swipe:', () {
    testWidgets('a swipe to the start side marks it as read, and the row goes back', (tester) async {
      final opened = <String>[];
      final moments = await tester.pumpMono(Sample(start: three, onOpen: (item) => opened.add(item.id)));
      final at = tester.getRect(find.text('The payment did not go through'));
      final finger = await tester.startGesture(at.center);
      await finger.moveBy(const Offset(-20, 0));
      await finger.moveBy(const Offset(-50, 0));
      await tester.pump();
      expect(tester.getRect(find.text('The payment did not go through')).left, lessThan(at.left - 40));
      await finger.moveBy(const Offset(-60, 0));
      await tester.pump();
      await finger.up();
      await tester.pumpAndSettle();
      expect(segment('Unread 1'), findsOneWidget);
      expect(tester.getRect(find.text('The payment did not go through')), at);
      expect(opened, isEmpty);
      expect(moments, isEmpty);
    });

    testWidgets('a short swipe, the other direction, and a read one do nothing', (tester) async {
      await tester.pumpMono(Sample(start: three));
      await tester.drag(row('The payment did not go through'), const Offset(-60, 0));
      await tester.drag(row('The payment did not go through'), const Offset(200, 0));
      await tester.drag(row('The report is ready'), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(segment('Unread 2'), findsOneWidget);
    });

    testWidgets('in a right-to-left layout, the swipe goes to the right', (tester) async {
      await tester.pumpMono(
        Sample(start: three),
        around: const Around(direction: TextDirection.rtl),
      );
      await tester.drag(row('The payment did not go through'), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(unread(app(tester).list!), 2);
      await tester.drag(row('The payment did not go through'), const Offset(200, 0));
      await tester.pumpAndSettle();
      expect(unread(app(tester).list!), 1);
    });

    testWidgets('a screen reader has the same action', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(Sample(start: three));
      const action = CustomSemanticsAction(label: 'Mark as read');
      expect(tester.semanticsOf(find.text('The payment did not go through')).customSemanticsActionIds, [
        CustomSemanticsAction.getIdentifier(action),
      ]);
      expect(tester.semanticsOf(find.text('The report is ready')).customSemanticsActionIds, isEmpty);
      semantics.dispose();
    });
  });

  testWidgets('notification-list/direction: the icon is at the right, and the texts keep their direction', (
    tester,
  ) async {
    await tester.pumpMono(
      Sample(start: groups([item(1, unread: true, title: 'photo-1.jpg')])),
      around: const Around(direction: TextDirection.rtl),
    );
    final box = tester.getRect(find.byType(NotificationRow));
    final icon = tester.getRect(find.descendant(of: find.byType(NotificationRow), matching: find.byType(MonoIcon)));
    expect(icon.center.dx, greaterThan(box.right - 40));
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text('photo-1.jpg'), matching: find.byType(RichText)).first,
    );
    expect(paragraph.textDirection, TextDirection.ltr);
    await tester.pumpMono(
      Sample(start: groups([item(1)]), unreadCount: 12, key: const ValueKey(2)),
      around: const Around(direction: TextDirection.rtl),
    );
    expect(segment('Unread \u20669+\u2069'), findsOneWidget);
  });

  group('the motion', () {
    final list = groups([item(3), item(2)], [for (var n = 1; n > -20; n--) item(n)]);
    List<MonoNotificationGroup> withNew(int count) =>
        groups([for (var n = count; n > 0; n--) item(10 + n), item(3), item(2)], list[1].items);

    testWidgets('notification-list/arrival-motion: the room opens, then it moves up by 16 px and fades in', (
      tester,
    ) async {
      await tester.pumpMono(Sample(start: list, height: 500));
      final first = top(tester, 'Notification 3');
      final height = tester.getSize(row('Notification 3')).height;
      app(tester).set(withNew(1));
      await tester.pump();
      final time = travelTime(tester.monoAt(find.byType(Sample)), height);
      expect(top(tester, 'Notification 3'), first);
      await tester.pump(time ~/ 2);
      expect(top(tester, 'Notification 3'), closeTo(first + height / 2, 2));
      await tester.pump(time ~/ 2 + const Duration(milliseconds: 1));
      expect(opacityOf(tester, 'Notification 11'), lessThan(0.05));
      expect(top(tester, 'Notification 11'), closeTo(first + 16, 1));
      await tester.pump(const Duration(milliseconds: 200));
      expect((opacityOf(tester, 'Notification 11'), top(tester, 'Notification 11')), (1, first));

      app(tester).set(list);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(opacityOf(tester, 'Notification 11'), 0);
      expect(top(tester, 'Notification 3'), first + height);
      await tester.pumpAndSettle();
      expect(top(tester, 'Notification 3'), first);
      expect(row('Notification 11'), findsNothing);
    });

    testWidgets('notification-list/arrival-together: more than one is one motion, 25 ms apart', (tester) async {
      await tester.pumpMono(Sample(start: list, height: 500));
      final height = tester.getSize(row('Notification 3')).height;
      app(tester).set(withNew(3));
      await tester.pump();
      await tester.pump(travelTime(tester.monoAt(find.byType(Sample)), 3 * height) + const Duration(milliseconds: 30));
      expect(opacityOf(tester, 'Notification 13'), greaterThan(opacityOf(tester, 'Notification 12')));
      expect(opacityOf(tester, 'Notification 12'), greaterThan(0));
      expect(opacityOf(tester, 'Notification 11'), 0);
      await tester.pumpAndSettle();
    });

    testWidgets('notification-list/arrival-place: the notifications that the user reads keep their place', (
      tester,
    ) async {
      await tester.pumpMono(Sample(start: list, height: 500));
      scrollOf(tester).jumpTo(300);
      await tester.pump();
      final before = top(tester, 'Notification -4');
      app(tester).set(withNew(2));
      await tester.pump();
      expect(top(tester, 'Notification -4'), before);
      expect(tester.binding.transientCallbackCount, 0);
      app(tester).set(groups([item(2)], list[1].items));
      await tester.pump();
      expect(top(tester, 'Notification -4'), before);
    });

    // The list builds 40 notifications at one time.
    for (final (had, came) in [(20, 50), (39, 60), (60, 50)]) {
      testWidgets('notification-list/arrival-place: $came arrive above $had, and the ones that the user reads stay', (
        tester,
      ) async {
        await tester.pumpMono(Sample(start: groups([for (var n = had; n > 0; n--) item(n)]), height: 500));
        scrollOf(tester).jumpTo(400);
        await tester.pumpAndSettle();
        final title = 'Notification ${had - 8}';
        final before = top(tester, title);
        app(tester).set(groups([for (var n = had + came; n > 0; n--) item(n, unread: n > had)]));
        await tester.pump();
        expect(top(tester, title), moreOrLessEquals(before, epsilon: 1));
        await tester.pumpAndSettle();
        expect(top(tester, title), moreOrLessEquals(before, epsilon: 1));
      });
    }

    testWidgets('notification-list/arrival-place: a list below the window does not scroll the page', (tester) async {
      final page = ScrollController();
      addTearDown(page.dispose);
      await tester.pumpMono(
        SingleChildScrollView(
          controller: page,
          child: Column(
            children: [
              const SizedBox(height: 3000, width: 10),
              Sample(start: list),
              const SizedBox(height: 3000, width: 10),
            ],
          ),
        ),
        alignment: null,
      );
      page.jumpTo(500);
      await tester.pump();
      app(tester).set(withNew(3));
      await tester.pumpAndSettle();
      expect(page.offset, 500);
    });

    testWidgets('notification-list/arrival-immediate: one that goes away gets no press and no reading', (tester) async {
      final semantics = tester.ensureSemantics();
      final opened = <String>[];
      await tester.pumpMono(Sample(start: list, height: 500, onOpen: (item) => opened.add(item.id)));
      app(tester).set(groups([item(2)], list[1].items));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tapAt(tester.getCenter(row('Notification 3')));
      expect(opened, isEmpty);
      expect(tester.spoken().where((text) => text.contains('Notification 3')), isEmpty);
      await tester.pumpAndSettle();
      semantics.dispose();
    });

    testWidgets('notification-list/arrival-immediate: a different filter, a read one, and an empty list do not move', (
      tester,
    ) async {
      await tester.pumpMono(Sample(start: three, height: 600));
      Future<void> expectStill(Future<void> Function() change) async {
        await change();
        await tester.pump();
        for (final row in tester.widgetList<Opacity>(
          find.ancestor(of: find.byType(NotificationRow), matching: find.byType(Opacity)),
        )) {
          expect(row.opacity, 1);
        }
      }

      await expectStill(() async => app(tester).read((_) => true));
      await expectStill(() async => app(tester).set(three));
      await expectStill(() => tester.tap(segment('Unread 2')));
      await expectStill(() async => app(tester).set(groups([])));
      await expectStill(() async => app(tester).set(three));
      await tester.pumpAndSettle();
    });

    testWidgets('notification-list/motion-reduced: the room opens in one step, and the fade stays', (tester) async {
      await tester.pumpMono(Sample(start: list, height: 500), around: const Around(reducedMotion: true));
      final first = top(tester, 'Notification 3');
      app(tester).set(withNew(1));
      await expectNoMovement(tester, row('Notification 3'), change: () async {});
      expect(top(tester, 'Notification 11'), first);
      app(tester).set(withNew(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      expect(opacityOf(tester, 'Notification 12'), inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 81));
      expect(opacityOf(tester, 'Notification 12'), 1);
    });
  });

  testWidgets('notification-list/no-direct-feedback: starts no haptic and no sound', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(Sample(start: three, height: 500));
    await tester.tap(row('The payment did not go through'));
    app(tester).set(groups([item(601, unread: true), ...three.first.items]));
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.contains('Haptic') || call.contains('Sound')), isEmpty);
  });

  endTests(
    'notification-list',
    build: (_) => Sample(start: three, height: 500),
    act: (tester) async {
      app(tester).set(groups([item(9, unread: true), ...three.first.items.skip(1)], three.last.items));
      await tester.pump();
    },
  );
}

/// The number of the unread notifications of the app.
int unread(List<MonoNotificationGroup> groups) =>
    groups.expand((group) => group.items).where((item) => item.unread).length;

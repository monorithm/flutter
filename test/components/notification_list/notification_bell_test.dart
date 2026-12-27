import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/notification_list/notification_content.dart';
import 'package:monorithm_ui/src/components/notification_list/notification_row.dart';

import '../../common/common_tests.dart';
import 'samples.dart';

const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);
const _phone = Around(size: Windows.phone);

void main() {
  SampleState app(WidgetTester tester) => tester.state(find.byType(Sample));
  final bell = find.byType(MonoNotificationBell);
  final list = find.byType(NotificationContent);
  Finder row(String title) => find.ancestor(of: find.text(title), matching: find.byType(NotificationRow));
  Finder button() => find.descendant(of: bell, matching: find.byType(MonoIconButton)).first;
  Future<void> open(WidgetTester tester) async {
    await tester.tap(button());
    await tester.pumpAndSettle();
  }

  final samples = <String, WidgetBuilder>{
    'no count': (_) => const Sample(bell: true, start: []),
    'a count': (_) => Sample(bell: true, start: three),
    'a wide count': (_) => Sample(bell: true, start: three, unreadCount: 12),
  };
  sizeTests('notification-list', samples);
  targetTests('notification-list', samples);
  for (final (name, around) in [('popover', _desktop), ('full screen', _phone)]) {
    backTests(
      'notification-list/$name',
      page: (_) => Sample(bell: true, start: three),
      open: open,
      surface: () => list,
      around: around,
    );
    changeTests(
      'notification-list/$name',
      page: (_) => Sample(bell: true, start: three, onSeeAll: () {}),
      open: open,
      content: () => list,
      around: around,
    );
  }

  testWidgets('notification-list/bell-name: the name has the full number', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpMono(Sample(bell: true, start: three, unreadCount: 1234));
    expect(tester.semanticsOf(button()).label, 'Notifications, 1,234 unread');
    await tester.pumpMono(Sample(bell: true, start: groups([item(1)]), key: const ValueKey(2)));
    expect(tester.semanticsOf(button()).label, 'Notifications');
    semantics.dispose();
  });

  testWidgets('notification-list/count: shows the number, 9+, or nothing', (tester) async {
    for (final (count, text) in [(3, '3'), (9, '9'), (10, '\u20669+\u2069')]) {
      await tester.pumpMono(Sample(bell: true, start: three, unreadCount: count));
      expect(find.text(text), findsOneWidget);
    }
    await tester.pumpMono(Sample(bell: true, start: three, unreadCount: 0));
    expect(find.byType(MonoBadgeCount), findsNothing);
  });

  testWidgets('notification-list/count-look: is at the top end corner, with a ring of 2 px', (tester) async {
    for (final direction in TextDirection.values) {
      for (final count in [1, 12]) {
        await tester.pumpMono(
          Sample(bell: true, start: three, unreadCount: count),
          around: _desktop.copyWith(direction: direction),
        );
        final box = tester.getRect(button());
        final badge = tester.getRect(find.byType(MonoBadgeCount));
        final overhang = direction == TextDirection.ltr ? badge.right - box.right : box.left - badge.left;
        expect(overhang, lessThanOrEqualTo(6), reason: '$direction $count');
        expect(badge.bottom, box.center.dy);
        if (count == 1) {
          expect(direction == TextDirection.ltr ? badge.left - box.center.dx : box.center.dx - badge.right, 2);
        }
        final ring =
            tester
                    .widget<DecoratedBox>(
                      find.ancestor(of: find.byType(MonoBadgeCount), matching: find.byType(DecoratedBox)).first,
                    )
                    .decoration
                as ShapeDecoration;
        expect(ring.shadows!.single.spreadRadius, 2);
        expect(ring.shadows!.single.color, tester.monoAt(bell).color.bg);
      }
    }
  });

  testWidgets('notification-list/role: the bell is a button, and the list is a dialog with its name', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final around in [_desktop, _phone]) {
      await tester.pumpMono(
        Sample(bell: true, start: three, key: ValueKey(around)),
        around: around,
      );
      final bell = tester.semanticsOf(button());
      expect((bell.flagsCollection.isButton, bell.hint), (true, 'Opens a dialog'));
      await open(tester);
      final dialog = find.semantics.byPredicate((node) => node.role == SemanticsRole.dialog);
      expect(dialog, findsOne);
      expect(dialog.evaluate().single.label, 'Notifications');
      await tester.systemBack();
      await tester.pumpAndSettle();
    }
    semantics.dispose();
  });

  testWidgets('notification-list/popover: 400 px, and its end edge aligns with the bell', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        Sample(bell: true, start: three, key: ValueKey(direction)),
        around: _desktop.copyWith(direction: direction),
      );
      await open(tester);
      final surface = tester.getRect(list);
      final box = tester.getRect(button());
      expect(surface.width, 400);
      expect(surface.top, box.bottom + 4);
      direction == TextDirection.ltr ? expect(surface.right, box.right) : expect(surface.left, box.left);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('notification-list/scroll: in the popover, the area is not more than 560 px high', (tester) async {
    await tester.pumpMono(
      Sample(bell: true, start: groups([for (var n = 60; n > 0; n--) item(n)])),
      around: const Around(size: Size(1280, 1400), density: MonoDensity.pointer),
      alignment: Alignment.topCenter,
    );
    await open(tester);
    final area = find.descendant(of: list, matching: find.byType(SingleChildScrollView)).last;
    expect(tester.getSize(area).height, 560);
  });

  // Phones in landscape, a small phone, and a low window. A phone has text of 300 % or less, and a desktop has 200 %.
  for (final (size, padding) in const [
    (Size(640, 320), EdgeInsets.fromLTRB(40, 0, 40, 20)),
    (Size(844, 390), EdgeInsets.fromLTRB(47, 0, 47, 21)),
    (Size(320, 480), EdgeInsets.only(top: 20)),
    (Size(1024, 300), EdgeInsets.zero),
  ]) {
    for (final textSize in [1.0, 2.0, 3.0]) {
      testWidgets('notification-list/scroll: with text of ${textSize * 100} %, all parts come into view in $size', (
        tester,
      ) async {
        await tester.pumpMono(
          Sample(bell: true, start: three, onSeeAll: () {}, title: 'Notifications of the project of the team'),
          around: Around(size: size, padding: padding, textSize: textSize),
          alignment: Alignment.topRight,
        );
        await open(tester);
        expect(tester.takeException(), isNull);
        final view = tester.getRect(list);
        final close = find.descendant(of: list, matching: find.byType(MonoIconButton));
        for (final control in [
          find.text('Mark all as read'),
          if (close.evaluate().isNotEmpty) close,
          find.text('All').first,
          find.text('The payment did not go through'),
          find.text('A person shared a list with you'),
          find.text('The report is ready'),
          find.text('See all'),
        ]) {
          await tester.tab();
          await tester.pumpAndSettle();
          final focus = FocusManager.instance.primaryFocus!.rect;
          expect(focus.contains(tester.getCenter(control)), isTrue, reason: '$control');
          expect(focus.top, greaterThan(view.top - 1), reason: '$control');
          expect(focus.bottom < view.bottom + 1 || focus.height > view.height, isTrue, reason: '$control');
        }
        // A finger on a notification also goes to the start and to the end.
        for (final (way, text) in [(2000.0, 'Notifications of the project of the team'), (-3000.0, 'See all')]) {
          await tester.dragFrom(view.center, Offset(0, way));
          await tester.pumpAndSettle();
          expect(find.descendant(of: list, matching: find.text(text)).hitTestable(), findsOneWidget);
        }
      });
    }
  }

  testWidgets('notification-list/scroll: the popover is not more than 560 px high when all of it scrolls', (
    tester,
  ) async {
    await tester.pumpMono(
      Sample(bell: true, start: groups([for (var n = 9; n > 0; n--) item(n)]), title: 'Notifications of a team ' * 9),
      around: const Around(size: Size(1280, 800), textSize: 3),
      alignment: Alignment.topRight,
    );
    await open(tester);
    expect(tester.getSize(list).height, 560);
    await tester.dragFrom(tester.getCenter(list), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.textContaining('Notifications of a team').hitTestable(), findsNothing);
    await tester.dragFrom(tester.getCenter(list), const Offset(0, -9000));
    await tester.pumpAndSettle();
    final end = tester.getRect(row('Notification 1'));
    expect(end.bottom, moreOrLessEquals(tester.getRect(list).bottom - 8, epsilon: 1));
    // The next frame keeps the place at the end.
    app(tester).read((item) => true);
    await tester.pumpAndSettle();
    expect(tester.getRect(row('Notification 1')), end);
  });

  testWidgets('notification-list/phone: fills the screen, and the content is in the safe area', (tester) async {
    const around = Around(size: Windows.phone, padding: EdgeInsets.fromLTRB(10, 40, 20, 30));
    await tester.pumpMono(
      Sample(bell: true, start: three, title: 'Notifications of the project of the team', onSeeAll: () {}),
      around: around,
    );
    await open(tester);
    final rect = tester.getRect(list);
    expect(rect, Rect.fromLTRB(10, 40, Windows.phone.width - 20, Windows.phone.height - 30));
    final close = find.descendant(of: list, matching: find.byType(MonoIconButton));
    expect(tester.getRect(close).right, lessThanOrEqualTo(rect.right));
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(list, findsNothing);
  });

  testWidgets('notification-list/resize: the list stays in its container while it is open', (tester) async {
    await tester.pumpMono(Sample(bell: true, start: three), around: _desktop);
    await open(tester);
    await tester.tap(find.text('Unread 2').first);
    await tester.pumpAndSettle();
    await tester.pumpMono(
      Sample(bell: true, start: three),
      around: const Around(size: Size(500, 900)),
    );
    expect(tester.getSize(list).width, 400);
    expect(row('The report is ready'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await open(tester);
    expect(tester.getSize(list).width, 500);
  });

  group('notification-list/focus:', () {
    for (final (name, around) in [('popover', _desktop), ('full screen', _phone)]) {
      testWidgets('in the $name, the surface gets it, and then the bell', (tester) async {
        final opened = <String>[];
        await tester.pumpMono(
          Sample(bell: true, start: three, onOpen: (item) => opened.add(item.id)),
          around: around,
        );
        await tester.tab();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(FocusManager.instance.primaryFocus?.debugLabel, 'notifications');
        // A long press on Enter does nothing in the list.
        for (var repeats = 0; repeats < 5; repeats++) {
          await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
        }
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(opened, isEmpty);
        expect(app(tester).list, three);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(list, findsNothing);
        expect(Focus.of(tester.element(find.descendant(of: bell, matching: find.byType(MonoBadgeCount)))), isNotNull);
        expect(FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<MonoIconButton>(), isNotNull);
      });

      testWidgets('in the $name, a screen reader reads that the list has it', (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpMono(Sample(bell: true, start: three), around: around);
        final focused = find.semantics.byPredicate((node) => node.flagsCollection.isFocused == Tristate.isTrue);
        List<(SemanticsRole, String)> read() => [for (final node in focused.evaluate()) (node.role, node.label)];
        await tester.tab();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(read(), [(SemanticsRole.dialog, 'Notifications')]);
        final dialog = focused.evaluate().single;
        await tester.tab();
        expect(read().single.$1, isNot(SemanticsRole.dialog));
        // The screen reader can go back to the list, for example with a press between two controls on the web.
        dialog.owner!.performAction(dialog.id, SemanticsAction.focus);
        await tester.pumpAndSettle();
        expect(read(), [(SemanticsRole.dialog, 'Notifications')]);
        expect(FocusManager.instance.primaryFocus?.debugLabel, 'notifications');
        semantics.dispose();
      });

      testWidgets('in the $name, a dialog of the notification keeps it, and then the bell gets it', (tester) async {
        await tester.pumpMono(
          Builder(
            builder: (context) => Sample(
              bell: true,
              start: three,
              onOpen: (_) => showMonoDialog(
                context: context,
                title: 'Delete this file?',
                description: 'The file goes to the trash.',
                confirmLabel: 'Delete',
                cancelLabel: 'Keep',
              ).ignore(),
            ),
          ),
          around: around,
        );
        await tester.tab();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        focusIn(tester, row('The report is ready'));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(list, findsNothing);
        expect(find.text('Delete this file?'), findsOneWidget);
        expect(Focus.of(tester.element(find.text('Keep').first)).hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<MonoIconButton>(), isNotNull);
      });
    }
  });

  fingerAndMouse('notification-list/open-item: a list that opened from the bell closes', (tester, press) async {
    for (final around in [_desktop, _phone]) {
      final opened = <String>[];
      await tester.pumpMono(
        Sample(bell: true, start: three, onOpen: (item) => opened.add(item.id), key: ValueKey(around)),
        around: around,
      );
      await press(button());
      await tester.pumpAndSettle();
      await press(row('A person shared a list with you'));
      await tester.pumpAndSettle();
      expect(opened, ['share']);
      expect(list, findsNothing);
    }
  });

  testWidgets('notification-list/open-item: a page that the notification opens stays', (tester) async {
    await tester.pumpMono(
      Builder(
        builder: (context) => Sample(
          bell: true,
          start: three,
          onOpen: (_) =>
              Navigator.of(context)
                  .push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const Center(child: Text('The file'))))
                  .ignore(),
        ),
      ),
      around: _phone,
    );
    await open(tester);
    await tester.tap(row('The report is ready'));
    await tester.pumpAndSettle();
    expect(find.text('The file'), findsOneWidget);
    expect(list, findsNothing);
  });

  testWidgets('notification-list/see-all: opens the full page', (tester) async {
    var pages = 0;
    final moments = await tester.pumpMono(
      Sample(bell: true, start: three, onSeeAll: () => pages++),
      around: _desktop,
    );
    await open(tester);
    await tester.tap(find.text('See all'));
    await tester.pumpAndSettle();
    expect(pages, 1);
    expect(list, findsNothing);
    expect(moments, const [
      MonoMomentEvent(MonoMoment.open, source: 'notification-list'),
      MonoMomentEvent(MonoMoment.press, source: 'notification-list'),
      MonoMomentEvent(MonoMoment.close, source: 'notification-list'),
    ]);
  });

  testWidgets('notification-list/moment: open, press, and close', (tester) async {
    for (final around in [_desktop, _phone]) {
      final states = <bool>[];
      final moments = await tester.pumpMono(
        Sample(bell: true, start: three, onOpenChanged: states.add, key: ValueKey(around)),
        around: around,
      );
      await open(tester);
      await tester.tap(row('The report is ready'));
      await tester.pumpAndSettle();
      expect(moments, const [
        MonoMomentEvent(MonoMoment.open, source: 'notification-list'),
        MonoMomentEvent(MonoMoment.press, source: 'notification-list'),
        MonoMomentEvent(MonoMoment.close, source: 'notification-list'),
      ], reason: '$around');
      expect(states, [true, false]);
    }
  });

  testWidgets('notification-list/motion: the full screen fades in for 150 ms and out for 100 ms', (tester) async {
    await tester.pumpMono(Sample(bell: true, start: three), around: _phone);
    double opacity() => tester
        .widgetList<FadeTransition>(find.ancestor(of: list, matching: find.byType(FadeTransition)))
        .fold(1, (all, one) => all * one.opacity.value);
    await tester.tap(button());
    await tester.pump();
    await tester.pump();
    final place = tester.getRect(list);
    await tester.pump(const Duration(milliseconds: 75));
    // Ease-out is past the middle at the half of the time.
    expect(opacity(), inExclusiveRange(0.5, 1));
    expect(tester.getRect(list), place);
    await tester.pump(const Duration(milliseconds: 76));
    expect(opacity(), 1);
    await tester.systemBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(opacity(), inExclusiveRange(0.5, 1));
    await tester.pump(const Duration(milliseconds: 51));
    await tester.pump();
    expect(list, findsNothing);
  });

  testWidgets('notification-list/arrival: the bell tells it while the list is closed, and while it is open', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final (index, around) in [_desktop, _phone].indexed) {
      final moments = await tester.pumpMono(
        Sample(bell: true, start: groups([item(1)]), key: ValueKey(around)),
        around: around,
      );
      for (final (step, opens) in [false, true].indexed) {
        if (opens) await open(tester);
        moments.clear();
        final n = 700 + 10 * index + step;
        app(tester).set(groups([item(n, unread: true), item(1)]));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(
          tester.spoken().where((text) => text == 'New notification: Notification $n'),
          hasLength(1),
          reason: '$around, open: $opens',
        );
        expect(moments, const [MonoMomentEvent(MonoMoment.notify, source: 'notification-list')]);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 2));
      }
      if (index == 0) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
    }
    semantics.dispose();
  });

  testWidgets('notification-list/arrival-place: an arrival in the popover does not scroll the page behind it', (
    tester,
  ) async {
    final page = ScrollController();
    addTearDown(page.dispose);
    final many = [for (var n = 60; n > 0; n--) item(n)];
    await tester.pumpMono(
      SingleChildScrollView(
        controller: page,
        child: Column(
          children: [
            const SizedBox(height: 700, width: 10),
            Sample(bell: true, start: groups(many)),
            const SizedBox(height: 3000, width: 10),
          ],
        ),
      ),
      around: _desktop,
      alignment: null,
    );
    page.jumpTo(600);
    await tester.pump();
    await open(tester);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    app(tester).set(groups([for (var n = 70; n > 60; n--) item(n, unread: true), ...many]));
    await tester.pumpAndSettle();
    expect(page.offset, 600);
    expect(list, findsOneWidget);
  });

  testWidgets('the app can open and close the list with a controller', (tester) async {
    for (final around in [_desktop, _phone]) {
      final controller = MonoOverlayController();
      await tester.pumpMono(
        Sample(bell: true, start: three, controller: controller, key: ValueKey(around)),
        around: around,
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(list, findsOneWidget);
      controller.close();
      await tester.pumpAndSettle();
      expect(list, findsNothing);
      controller.open();
      await tester.pumpAndSettle();
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
      await tester.pumpMono(const SizedBox());
      controller.dispose();
    }
  });

  for (final (name, around) in [('popover', _desktop), ('full screen', _phone)]) {
    testWidgets('notification-list/moment: the app removes an open bell, and gets its close ($name)', (tester) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      final states = <bool>[];
      Widget page({required bool shows}) => shows
          ? Sample(bell: true, start: three, controller: controller, onOpenChanged: states.add)
          : const SizedBox();
      final moments = await tester.pumpMono(page(shows: true), around: around);
      await open(tester);
      await tester.pumpMono(page(shows: false), around: around, moments: moments);
      await tester.pumpAndSettle();
      expect(moments, const [
        MonoMomentEvent(MonoMoment.open, source: 'notification-list'),
        MonoMomentEvent(MonoMoment.close, source: 'notification-list'),
      ]);
      expect(states, [true, false]);
      expect(controller.isOpen, isFalse);
      // The bell comes back, for example with its page. The list does not open by itself.
      await tester.pumpMono(page(shows: true), around: around, moments: moments);
      await tester.pumpAndSettle();
      expect(list, findsNothing);
      expect(states, [true, false]);
    });

    testWidgets('an open bell that goes away with the state that gets its close gives no error ($name)', (
      tester,
    ) async {
      final states = <bool>[];
      await tester.pumpMono(_Page(onOpenChanged: states.add), around: around);
      await open(tester);
      expect(find.text('open'), findsOneWidget);
      await tester.pumpMono(const SizedBox(), around: around);
      await tester.pumpAndSettle();
      expect(states, [true, false]);
    });

    testWidgets('an error of the app in onOpenChanged of a removed bell is not hidden ($name)', (tester) async {
      // No state of the app goes away with the bell.
      Widget page({required bool shows}) => shows
          ? MonoNotificationBell(
              groups: three,
              onOpen: (_) {},
              onOpenChanged: (open) => open ? null : throw StateError('of the app'),
            )
          : const SizedBox();
      await tester.pumpMono(page(shows: true), around: around);
      await open(tester);
      await tester.pumpMono(page(shows: false), around: around);
      expect(tester.takeException(), isStateError);
    });

    testWidgets('an app that gives a controller, and takes it away again, keeps the state of the list ($name)', (
      tester,
    ) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      final states = <bool>[];
      Future<int> show(MonoOverlayController? controller) async {
        await tester.pumpMono(
          Sample(bell: true, start: three, controller: controller, onOpenChanged: states.add),
          around: around,
        );
        await tester.pumpAndSettle();
        return list.evaluate().length;
      }

      await show(null);
      await open(tester);
      // The controller of the app is closed.
      expect(await show(controller), 0);
      expect(await show(null), 0);
      expect(states, [true, false]);
      await show(controller);
      controller.open();
      await tester.pumpAndSettle();
      expect(await show(null), 1);
      expect(states, [true, false, true]);
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(list, findsNothing);
      expect(states, [true, false, true, false]);
    });

    testWidgets('notification-list end: the bell can go away while the $name is open', (tester) async {
      await tester.pumpMono(Sample(bell: true, start: three), around: around);
      await open(tester);
      await tester.pumpMono(const SizedBox(), around: around);
      await tester.pumpAndSettle();
      expect(list, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}

/// A page of the app that keeps the state of the list. It goes away together with the bell.
class _Page extends StatefulWidget {
  const _Page({required this.onOpenChanged});

  final ValueChanged<bool> onOpenChanged;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(_open ? 'open' : 'closed'),
      Sample(
        bell: true,
        start: three,
        onOpenChanged: (open) {
          widget.onOpenChanged(open);
          setState(() => _open = open);
        },
      ),
    ],
  );
}

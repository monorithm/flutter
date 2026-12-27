import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/common_tests.dart';

const _names = ['Orders', 'Products', 'Sales'];
const _phone = Around(padding: EdgeInsets.only(top: 47, bottom: 34));
const _wide = Around(size: Windows.desktop, density: MonoDensity.pointer);

final _groups = [
  MonoDestinationGroup(
    destinations: [for (final name in _names) MonoDestination(label: name, icon: const MonoIcon(MonoIcons.box))],
  ),
];

/// A bar in a widget of the app.
class _OwnBar extends StatelessWidget {
  const _OwnBar(this.bar);

  final Widget bar;

  @override
  Widget build(BuildContext context) => bar;
}

/// A second widget of the app, thus the framework makes the bar again.
class _OtherBar extends _OwnBar {
  const _OtherBar(super.bar);
}

void main() {
  final head = find.descendant(of: find.byType(MonoPageHead), matching: find.byType(MonoText));

  group('app-shell/page-title: a bar in a widget of the app tells the page about its title', () {
    testWidgets('the bar of a phone, in the first frame and after each change of the destination', (tester) async {
      Widget app(int index) => MonoAppShell(
        label: 'Main',
        groups: _groups,
        currentIndex: index,
        onSelected: (_) {},
        phoneHeaderBuilder: (context, index) => switch (index) {
          0 => _OwnBar(MonoAppBar.primary(title: _names[0])),
          1 => const _OtherBar(MonoAppBar.account(switcher: Text('Sample shop'))),
          _ => _OtherBar(MonoAppBar.primary(title: _names[2])),
        },
        builder: (context, index) => MonoPageBody(
          head: MonoPageHead(title: _names[index]),
          child: Text('Page $index'),
        ),
      );
      for (final index in [0, 1, 2, 1, 0, 2, 0]) {
        await tester.pumpMono(app(index), around: _phone, alignment: null);
        await tester.pumpAndSettle();
        expect(find.text('Page $index').hitTestable(), findsOneWidget);
        // The account bar has no title, thus the head shows it.
        expect(head.hitTestable(), index == 1 ? findsOneWidget : findsNothing, reason: _names[index]);
      }
    });

    testWidgets('the first frame has the title one time', (tester) async {
      await tester.pumpMono(
        MonoAppShell(
          label: 'Main',
          groups: _groups,
          currentIndex: 0,
          onSelected: (_) {},
          phoneHeaderBuilder: (context, index) => _OwnBar(MonoAppBar.primary(title: _names[index])),
          builder: (context, index) => MonoPageBody(
            head: MonoPageHead(title: _names[index]),
            child: const Text('Page'),
          ),
        ),
        around: _phone,
        alignment: null,
      );
      expect(head, findsNothing);
    });

    testWidgets('the bar of a page body, also when it gets its title later', (tester) async {
      Widget page(MonoAppBar bar) => MonoPageBody(
        appBar: _OwnBar(bar),
        head: const MonoPageHead(title: 'Order 1042'),
        child: const Text('Page'),
      );
      await tester.pumpMono(page(const MonoAppBar.detail(title: 'Order 1042')), around: _phone, alignment: null);
      expect(head, findsNothing);
      await tester.pumpMono(page(const MonoAppBar.cover()), around: _phone, alignment: null);
      await tester.pumpAndSettle();
      expect(head, findsOneWidget);
      await tester.pumpMono(page(const MonoAppBar.detail(title: 'Order 1042')), around: _phone, alignment: null);
      await tester.pumpAndSettle();
      expect(head, findsNothing);
    });
  });

  group('app-shell/page-title: a detail page of a router next to a breadcrumb in the header', () {
    Widget app({bool hasPath = true, bool hasHead = true, bool isOwn = false, bool twoBars = false}) {
      final header = MonoAppBar.header(
        start: const MonoAppShellToggle(),
        child: hasPath
            ? MonoBreadcrumb(
                items: [
                  MonoBreadcrumbItem(label: 'Orders', onPressed: () {}),
                  const MonoBreadcrumbItem(label: 'Order 1042'),
                ],
              )
            : const Text('Sample shop'),
      );
      return MonoAppShell.router(
        label: 'Main',
        groups: _groups,
        currentIndex: 0,
        onSelected: (_) {},
        detail: true,
        header: isOwn ? _OwnBar(header) : header,
        phoneHeader: twoBars ? const MonoAppBar.primary(title: 'Orders') : null,
        child: Navigator(
          pages: [
            MonoPage<void>(
              child: MonoPageBody(
                appBar: const MonoAppBar.detail(title: 'Order 1042', backTo: 'Orders'),
                head: hasHead ? const MonoPageHead(title: 'Order 1042', text: 'Paid') : null,
                child: const Text('Page'),
              ),
            ),
          ],
          onDidRemovePage: (_) {},
        ),
      );
    }

    final bar = find.descendant(of: find.byType(MonoPageBody), matching: find.byType(MonoAppBar));

    testWidgets('the page shows no bar from 768 px, and it shows its bar on a phone', (tester) async {
      for (final isOwn in [false, true]) {
        for (final (around, count) in [(_wide, 0), (const Around(size: Size(800, 1000)), 0), (_phone, 1), (_wide, 0)]) {
          await tester.pumpMono(app(isOwn: isOwn), around: around, alignment: null);
          await tester.pumpAndSettle();
          expect(bar, findsNWidgets(count), reason: '$around');
          expect(head, findsNWidgets(count == 0 ? 2 : 1), reason: '$around');
        }
      }
    });

    testWidgets('the bar stays with no breadcrumb, and for a page with no head', (tester) async {
      await tester.pumpMono(app(hasPath: false), around: _wide, alignment: null);
      expect(bar, findsOneWidget);
      await tester.pumpMono(app(hasHead: false), around: _wide, alignment: null);
      expect(bar, findsOneWidget);
    });

    for (final isOwn in [false, true]) {
      testWidgets(
        'the bar with Back shows for a page that the breadcrumb does not name, ${isOwn ? 'own bar' : 'MonoAppBar'}',
        (tester) async {
          Widget shop({String? order, required bool isNamed}) {
            final header = MonoAppBar.header(
              child: MonoBreadcrumb(
                items: [
                  MonoBreadcrumbItem(label: 'Sample shop', onPressed: () {}),
                  const MonoBreadcrumbItem(label: 'Orders'),
                  if (order != null && isNamed) MonoBreadcrumbItem(label: order),
                ],
              ),
            );
            MonoPage<void> page(String title, {String? backTo}) => MonoPage(
              key: ValueKey(title),
              child: MonoPageBody(
                appBar: MonoAppBar.detail(title: title, backTo: backTo, onBack: () {}),
                head: MonoPageHead(title: title, text: 'Paid'),
                child: Text('Page of $title'),
              ),
            );
            return MonoAppShell.router(
              label: 'Main',
              groups: _groups,
              currentIndex: 0,
              onSelected: (_) {},
              detail: order != null,
              header: isOwn ? _OwnBar(header) : header,
              child: Navigator(
                pages: [
                  page('Orders'),
                  if (order != null) page(order, backTo: 'Orders'),
                ],
                onDidRemovePage: (_) {},
              ),
            );
          }

          Finder barOf(String title) => find.descendant(
            of: find.ancestor(
              of: find.text('Page of $title', skipOffstage: false),
              matching: find.byType(MonoPageBody, skipOffstage: false),
            ),
            matching: find.byType(MonoAppBar, skipOffstage: false),
            skipOffstage: false,
          );
          Future<void> show({String? order, required bool isNamed}) => tester.pumpMono(
            shop(order: order, isNamed: isNamed),
            around: _wide,
            alignment: null,
          );

          await show(isNamed: false);
          await tester.pumpAndSettle();
          expect(barOf('Orders'), findsNothing);
          await show(order: 'Order 1042', isNamed: false);
          await tester.pumpAndSettle();
          expect(barOf('Order 1042').hitTestable(), findsOneWidget);
          expect(find.backButton().hitTestable(), findsOneWidget);
          await show(isNamed: false);
          await tester.pumpAndSettle();

          // The breadcrumb has a level for the page. No bar comes or goes while the pages move.
          await show(order: 'Order 1042', isNamed: true);
          await tester.pump();
          for (var step = 0; step < 40; step++) {
            expect(barOf('Order 1042'), findsNothing, reason: 'in, step $step');
            expect(barOf('Orders'), findsNothing, reason: 'in, step $step');
            await tester.pump(const Duration(milliseconds: 16));
          }
          await show(isNamed: true);
          await tester.pump();
          for (var step = 0; step < 40; step++) {
            expect(barOf('Order 1042'), findsNothing, reason: 'out, step $step');
            expect(barOf('Orders'), findsNothing, reason: 'out, step $step');
            await tester.pump(const Duration(milliseconds: 16));
          }
          await tester.pumpAndSettle();
          expect(find.text('Page of Orders').hitTestable(), findsOneWidget);
        },
      );
    }

    testWidgets('a detail page that openDetail opens keeps its bar, because the header does not know the page', (
      tester,
    ) async {
      late BuildContext place;
      await tester.pumpMono(
        MonoAppShell(
          label: 'Main',
          groups: _groups,
          currentIndex: 0,
          onSelected: (_) {},
          header: const MonoAppBar.header(
            child: MonoBreadcrumb(items: [MonoBreadcrumbItem(label: 'Orders')]),
          ),
          builder: (context, index) => Builder(
            builder: (context) {
              place = context;
              return const MonoPageBody(child: Text('List'));
            },
          ),
        ),
        around: _wide,
        alignment: null,
      );
      MonoAppShell.openDetail<void>(
        place,
        (_) => const MonoPageBody(
          appBar: MonoAppBar.detail(title: 'Order 1042', backTo: 'Orders'),
          head: MonoPageHead(title: 'Order 1042', text: 'Paid'),
          child: Text('Page'),
        ),
      ).ignore();
      await tester.pumpAndSettle();
      expect(bar.hitTestable(), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Back')), findsOneWidget);
    });

    testWidgets('a debug build tells one time about two bars on a phone', (tester) async {
      final lines = <String>[];
      final before = debugPrint;
      debugPrint = (line, {wrapWidth}) => lines.add('$line');
      try {
        await tester.pumpMono(app(twoBars: true), around: _wide, alignment: null);
        await tester.pumpMono(app(), around: _phone, alignment: null);
        expect(lines, isEmpty);
        await tester.pumpMono(app(twoBars: true), around: _phone, alignment: null);
        await tester.pumpMono(app(twoBars: true, hasHead: false), around: _phone, alignment: null);
        await tester.pumpAndSettle();
      } finally {
        debugPrint = before;
      }
      expect(lines, hasLength(1));
      expect(lines.single, contains('phoneHeader: order == null ?'));
    });
  });
}

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/destination.dart';
import 'package:monorithm_ui/src/components/navigation_rail/navigation_rail.dart';
import 'package:monorithm_ui/src/components/sidebar/sidebar.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';

import '../common/common_tests.dart';

void main() {
  const icon = MonoIcon(MonoIcons.box);
  const orders = MonoDestination(label: 'Orders', icon: icon);
  const inbox = MonoDestination(id: 'inbox', label: 'Messages', icon: icon);

  test('the id of a destination is its label, unless the app gives an id', () {
    expect(orders.id, 'Orders');
    expect((inbox.id, inbox.label), ('inbox', 'Messages'));
  });

  Widget sidebar(List<MonoDestination> first, [List<MonoDestination> second = const []]) => SizedBox(
    height: 600,
    child: MonoSidebar(
      label: 'Main',
      groups: [
        MonoDestinationGroup(label: 'Sell', destinations: first),
        MonoDestinationGroup(label: 'Page', destinations: second),
      ],
      currentIndex: 0,
      onSelected: (_) {},
    ),
  );
  Widget rail(List<MonoDestination> first, [List<MonoDestination> second = const []]) => SizedBox(
    height: 600,
    child: MonoNavigationRail(label: 'Main', destinations: [...first, ...second], currentIndex: 0, onSelected: (_) {}),
  );

  for (final (name, bar) in [('MonoSidebar', sidebar), ('MonoNavigationRail', rail)]) {
    testWidgets('two destinations with the same id give a clear error: $name', (tester) async {
      await tester.pumpMono(bar([orders, inbox]));
      expect(tester.takeException(), isNull);
      for (final (list, id) in [
        ([orders], 'Orders'),
        ([const MonoDestination(id: 'inbox', label: 'Inbox', icon: icon)], 'inbox'),
      ]) {
        await tester.pumpMono(bar([orders, inbox], list));
        final error = tester.takeException();
        expect(error, isAssertionError);
        expect('$error', allOf(contains(name), contains('the id "$id"')));
      }
      // The same label is correct when the ids are different.
      await tester.pumpMono(bar([orders, inbox], [const MonoDestination(id: 'team', label: 'Orders', icon: icon)]));
      expect(tester.takeException(), isNull);
      expect(find.text('Orders').hitTestable(), findsAtLeastNWidgets(2));
    });
  }
}

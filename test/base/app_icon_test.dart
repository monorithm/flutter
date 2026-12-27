// An app can give an `Icon` of Flutter where a component takes an icon. It has the size and the color of an icon of the design.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/feed_video/feed_action.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';

import '../common/common_tests.dart';

const _icon = Icon(IconData(0xe000));
const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);

void main() {
  /// Examines the icon of the app. It gives the color.
  Color? look(WidgetTester tester) {
    final place = tester.element(find.byType(Icon).first);
    final (icon, text) = (IconTheme.of(place), DefaultTextStyle.of(place).style);
    expect((icon.size, icon.color), (IconSize.maybeOf(place), text.color), reason: 'As an icon of the design');
    return icon.color;
  }

  final parts = <String, (Widget, Around, Color Function(MonoColor color))>{
    'an empty state': (
      const MonoEmptyState(icon: _icon, title: 'No orders', text: 'Orders show here.'),
      _desktop,
      (color) => color.fg2,
    ),
    'a list row': (MonoListRow.link(start: _icon, title: 'Orders', onPressed: () {}), _desktop, (color) => color.fg2),
    'a message of a table': (
      MonoDataTable<int>(
        label: 'Orders',
        rows: const [],
        rowId: (row) => '$row',
        columns: [MonoDataTableColumn.text(id: 'name', header: 'Name', value: (row) => '$row')],
        empty: const MonoDataTableMessage(title: 'Your orders show here', icon: _icon),
      ),
      _desktop,
      (color) => color.fgMuted,
    ),
    'an action on a picture': (
      FeedActionLook(
        isOnPicture: true,
        child: MonoFeedAction(label: 'Save', icon: _icon, onPressed: () {}),
      ),
      const Around(brightness: Brightness.light),
      (color) => color.mediaFg,
    ),
  };
  for (final MapEntry(key: name, value: (part, around, colorOf)) in parts.entries) {
    testWidgets('an icon of the app has the look of an icon of the design in $name', (tester) async {
      await tester.pumpMono(part, around: around);
      expect(look(tester), colorOf(tester.monoAt(find.byType(Icon).first).color));
    });
  }

  testWidgets('an icon of the app has the look of an icon of the design in a notification', (tester) async {
    await tester.pumpMono(
      MonoNotificationList(
        groups: [
          MonoNotificationGroup(
            label: 'Today',
            items: [
              MonoNotification(
                id: '1',
                title: 'The payment did not go through',
                time: DateTime(2026, 12, 27, 10),
                icon: _icon,
                tone: MonoNotificationTone.danger,
              ),
            ],
          ),
        ],
        onOpen: (_) {},
        clock: () => DateTime(2026, 12, 27, 12),
      ),
      around: _desktop,
    );
    expect(look(tester), isNot(tester.monoAt(find.byType(Icon).first).color.fg));
  });

  testWidgets('an icon of the app in a menu is red for an action that deletes', (tester) async {
    await tester.pumpMono(
      MonoMenu(
        label: 'Actions',
        items: [MonoMenuItem(label: 'Edit', onSelected: () {})],
        destructive: MonoMenuItem(label: 'Delete', icon: _icon, onSelected: () {}),
        builder: (context, controller) => MonoButton(onPressed: controller.toggle, child: const Text('More')),
      ),
      around: _desktop,
    );
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(look(tester), tester.monoAt(find.byType(Icon).first).color.dangerText);
  });
}

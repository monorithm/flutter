// A turn of the phone makes the window low, and a lazy list then removes the rows at its end. A field in such a row keeps its
// open sheet or its open screen, with the work of the user in it.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/controlled_route.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_route.dart';

import '../common/common_tests.dart';

const _portrait = Around(size: Size(390, 844));
const _landscape = Around(size: Size(844, 390));

void main() {
  /// The field is the last row, near the bottom of a phone.
  Widget list(Widget field) => ListView.builder(
    itemCount: 13,
    itemBuilder: (context, index) => index < 12 ? SizedBox(height: 60, child: Text('Row $index')) : field,
  );
  final select = MonoSelect<int>(
    label: 'Country',
    options: [for (var i = 0; i < 30; i++) MonoSelectOption(value: i, label: 'Country $i')],
  );
  final combobox = MonoCombobox<int>(
    label: 'Country',
    options: [for (var i = 0; i < 30; i++) MonoComboboxOption(value: i, label: 'Country $i')],
  );

  Future<void> turn(WidgetTester tester, Widget page, void Function() isSame) async {
    for (final around in [_landscape, _portrait]) {
      await tester.pumpMono(page, around: around);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      isSame();
    }
  }

  /// After the close, the list removes the row as each other row out of view.
  void isFree(WidgetTester tester) {
    for (final type in [ControlledRoute, ControlledSheet]) {
      expect(find.byType(type, skipOffstage: false), findsNothing);
    }
  }

  testWidgets('a select in the last row of a lazy list keeps its open sheet when the phone turns', (tester) async {
    final page = list(select);
    await tester.pumpMono(page, around: _portrait);
    await tester.tap(find.byWidget(select));
    await tester.pumpAndSettle();
    expect(find.text('Country 1'), findsOneWidget);
    await turn(tester, page, () => expect(find.text('Country 1'), findsOneWidget));
    await tester.tap(find.text('Country 1'));
    await tester.pumpAndSettle();
    expect(find.text('Country 1'), findsOneWidget, reason: 'The field shows the option');
    expect(find.text('Country 2'), findsNothing);
  });

  testWidgets('a combobox in the last row of a lazy list keeps its search when the phone turns', (tester) async {
    final page = list(combobox);
    await tester.pumpMono(page, around: _portrait);
    await tester.tap(find.byWidget(combobox));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, 'Country 2');
    await tester.pumpAndSettle();
    await turn(tester, page, () {
      expect(tester.widget<EditableText>(find.byType(EditableText).last).controller.text, 'Country 2');
      expect(find.text('Country 1'), findsNothing);
    });
  });

  testWidgets('a date picker in the last row of a lazy list keeps its month when the phone turns', (tester) async {
    final page = list(const MonoDatePicker(label: 'Date', today: MonoDate(2026, 12, 27)));
    await tester.pumpMono(page, around: _portrait);
    await tester.tap(find.bySemanticsLabel(RegExp('calendar')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Next month'));
    await tester.pumpAndSettle();
    expect(find.textContaining('January'), findsWidgets);
    await turn(tester, page, () => expect(find.textContaining('January'), findsWidgets));
  });

  testWidgets('after the close, the list removes the row out of view', (tester) async {
    for (final (name, field) in [('sheet', select), ('screen', combobox)]) {
      final page = list(field);
      await tester.pumpMono(page, around: _portrait);
      await tester.tap(find.byWidget(field));
      await tester.pumpAndSettle();
      await tester.pumpMono(page, around: _landscape);
      await tester.pumpAndSettle();
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsNothing, reason: name);
      // The combobox has the focus again, and a list keeps a field with the focus.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      isFree(tester);
      await tester.pumpMono(const SizedBox());
    }
  });
}

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/common_tests.dart';

const _tablet = Around(size: Size(834, 1112));

final _options = [for (var i = 0; i < 4; i++) MonoComboboxOption(value: i, label: 'Option $i')];

Widget _search(String kind) => kind == 'combobox'
    ? MonoCombobox<int>(label: 'Field', options: _options)
    : MonoMultiCombobox<int>(label: 'Field', options: _options);

/// The box of the search field, below its label.
Offset _box(WidgetTester tester) =>
    tester
        .getRect(find.byWidgetPredicate((widget) => widget is MonoCombobox || widget is MonoMultiCombobox))
        .bottomCenter -
    const Offset(0, 20);

/// The end of a search, for each of the fields that have one.
void main() {
  for (final kind in ['combobox', 'multi-combobox']) {
    for (final way in ['a screen reader goes to a different field', 'the app opens a dialog']) {
      testWidgets('$kind/dismiss: the open list closes with no error when $way', (tester) async {
        late BuildContext page;
        await tester.pumpMono(
          Builder(
            builder: (context) {
              page = context;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MonoTextField(label: 'Name'),
                  _search(kind),
                ],
              );
            },
          ),
          around: _tablet,
        );
        await tester.tapAt(_box(tester));
        await tester.pumpAndSettle();
        expect(find.text('Option 1'), findsOneWidget);
        if (way.contains('reader')) {
          tester.semantics.tap(find.semantics.byLabel('Name'));
        } else {
          unawaited(
            showMonoDialog(
              context: page,
              title: 'You are signed out',
              description: 'Sign in again.',
              confirmLabel: 'Sign in',
              cancelLabel: 'Later',
            ),
          );
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Option 1'), findsNothing);
      });
    }
  }

  for (final kind in ['combobox', 'multi-combobox', 'phone field']) {
    testWidgets('the app removes a $kind while its full-screen search closes, and changes the direction', (
      tester,
    ) async {
      final isDone = ValueNotifier(false);
      addTearDown(isDone.dispose);
      final page = ValueListenableBuilder(
        valueListenable: isDone,
        builder: (context, value, _) => value
            ? const Text('Next step')
            : kind == 'phone field'
            ? const MonoPhoneField(label: 'Field')
            : _search(kind),
      );
      await tester.pumpMono(page);
      kind == 'phone field'
          ? await tester.tap(find.bySemanticsLabel(RegExp('[Cc]ountry')).first)
          : await tester.tapAt(_box(tester));
      await tester.pumpAndSettle();
      expect(tester.state<NavigatorState>(find.byType(Navigator).first).canPop(), isTrue);
      await tester.systemBack();
      isDone.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pumpMono(page, around: const Around(direction: TextDirection.rtl), settle: false);
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(find.text('Next step'), findsOneWidget);
    });
  }

  testWidgets('the keyboard does not cover the selected option of a full-screen search', (tester) async {
    final page = MonoCombobox<int>(
      label: 'Field',
      initialValue: 28,
      options: [for (var i = 0; i < 30; i++) MonoComboboxOption(value: i, label: 'Option $i')],
    );
    final list = find.byType(CustomScrollView);
    Finder row(int number) => find.descendant(of: list.last, matching: find.text('Option $number'));
    Future<void> keyboard(double height) async {
      for (final part in height > 0 ? [0.3, 0.7, 1.0] : [0.0]) {
        await tester.pumpMono(page, around: Around(keyboard: 336 * part), settle: false);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
    }

    await tester.pumpMono(page);
    await tester.tapAt(_box(tester));
    await tester.pumpAndSettle();
    await keyboard(336);
    expect(tester.getRect(row(28)).bottom, lessThanOrEqualTo(844 - 336));

    // The user scrolls to a different option, and then goes back to the text.
    await keyboard(0);
    await tester.drag(list.last, const Offset(0, 3000));
    await tester.pumpAndSettle();
    final before = tester.getRect(row(2)).top;
    await keyboard(336);
    expect(tester.getRect(row(2)).top, before);
  });
}

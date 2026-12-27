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
}

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_header.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_view.dart';

import '../../common/common_tests.dart';
import 'sheet_tester.dart';

/// A sheet with one state for all its parts.
class Order extends StatefulWidget {
  const Order({super.key, this.rows = 4});

  final int rows;

  @override
  State<Order> createState() => _OrderState();
}

class _OrderState extends State<Order> {
  int _items = 1;

  @override
  Widget build(BuildContext context) => MonoSheet(
    title: _items == 1 ? 'One item' : 'More items',
    count: _items,
    header: Text('Header $_items'),
    footer: button('Buy for ${_items * 12} EUR', (context) => Navigator.pop(context, '$_items')),
    child: Column(
      children: [
        button('Add', (_) => setState(() => _items++)),
        Text('Content $_items'),
        Rows(count: widget.rows),
      ],
    ),
  );
}

/// A space and a content.
const EdgeInsetsGeometry space = EdgeInsetsDirectional.fromSTEB(30, 20, 10, 40);
const Widget content = SizedBox(height: 100, width: double.infinity);

/// A button that opens a sheet with the widget of [builder].
Widget opener(
  WidgetBuilder builder, {
  ValueChanged<String?>? onResult,
  MonoSheetSnap initialSnap = MonoSheetSnap.half,
}) => button('Open', (context) async {
  final result = await showMonoSheet<String>(context: context, builder: builder, initialSnap: initialSnap);
  onResult?.call(result);
});

void main() {
  for (final (name, around) in [('a bottom sheet', const Around()), ('a side sheet', pointer)]) {
    testWidgets('bottom-sheet/footer: one setState changes all the parts of $name in the same frame', (tester) async {
      final results = <String?>[];
      final semantics = tester.ensureSemantics();
      await tester.openSheet(opener((_) => const Order(), onResult: results.add), around: around);
      void expectItems(int items) {
        expect(find.text(items == 1 ? 'One item' : 'More items'), findsOneWidget);
        expect(find.descendant(of: find.byType(SheetHeader), matching: find.text('$items')), findsOneWidget);
        expect(find.text('Header $items'), findsOneWidget);
        expect(find.text('Content $items'), findsOneWidget);
        expect(find.text('Buy for ${items * 12} EUR'), findsOneWidget);
      }

      expectItems(1);
      await tester.tap(find.text('Add'));
      await tester.pump();
      expectItems(2);
      expect(find.semantics.byLabel('More items'), findsWidgets);
      await tester.tap(find.text('Buy for 24 EUR'));
      await tester.pumpAndSettle();
      expect(results, ['2']);
      semantics.dispose();
    });
  }

  testWidgets(
    'bottom-sheet/snap-values: a different widget with a MonoSheet keeps the place, the focus, and the scroll',
    (tester) async {
      final isLoaded = ValueNotifier(false);
      addTearDown(isLoaded.dispose);
      await tester.openSheet(
        opener(
          (_) => ValueListenableBuilder(
            valueListenable: isLoaded,
            builder: (_, value, _) =>
                value ? const Order(rows: 40) : const MonoSheet(title: 'Options', child: SizedBox(height: 600)),
          ),
        ),
      );
      expect((tester.sheetX, focus()), (half, 'sheet title'));
      final view = tester.state(find.byType(SheetView));
      isLoaded.value = true;
      await tester.pump();
      expect(find.text('One item'), findsOneWidget);
      expect((tester.sheetX, focus()), (half, 'sheet title'));
      expect(tester.state(find.byType(SheetView)), view);
      // The new content goes to Full, and then it scrolls.
      await tester.dragBy(tester.getCenter(find.text('Row 2')), [-40, -300, -300]);
      await tester.pumpAndSettle();
      expect(tester.sheetX, full);
      expect(find.text('Header 1').hitTestable(), findsOneWidget);
      expect(find.text('Content 1').hitTestable(), findsNothing);
    },
  );

  testWidgets(
    'bottom-sheet/close-refused: a PopScope around the MonoSheet refuses a drag, Back, and the close button',
    (tester) async {
      var asks = 0;
      await tester.openSheet(
        opener(
          (_) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (_, _) => asks++,
            child: const MonoSheet(title: 'Options', child: Rows()),
          ),
        ),
      );
      await tester.dragBy(tester.getCenter(handle), [100, 200, 100]);
      await tester.pumpAndSettle();
      await tester.systemBack();
      await tester.pumpAndSettle();
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect((asks, tester.sheetX), (3, half));
    },
  );

  testWidgets('bottom-sheet/close-refused: a form in the sheet asks about a change that the user did not send', (
    tester,
  ) async {
    final form = MonoFormController();
    addTearDown(form.dispose);
    final sent = <Object?>[];
    var asks = 0;
    await tester.openSheet(
      opener(
        (_) => ListenableBuilder(
          listenable: form,
          builder: (_, child) => PopScope(
            canPop: !form.isChanged,
            onPopInvokedWithResult: (didPop, _) => didPop ? null : asks++,
            child: child!,
          ),
          child: MonoSheet(
            title: 'Address',
            child: MonoForm(
              controller: form,
              scrolls: false,
              submitLabel: 'Send',
              onSubmit: (data) async {
                sent.add(data['city']);
                return null;
              },
              children: const [MonoTextField(label: 'City', name: 'city')],
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'Sample City');
    await tester.pumpAndSettle();
    await tester.dragBy(tester.getCenter(handle), [40, 200, 100]);
    await tester.pumpAndSettle();
    expect((asks, tester.sheetX), (1, tester.engine.rest));
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(sent, ['Sample City']);
    await tester.dragBy(tester.getCenter(handle), [40, 200, 100]);
    await tester.pumpAndSettle();
    expect(asks, 1);
    expect(sheet, findsNothing);
  });

  for (final (name, isList, footer, left) in [
    ('a list', true, null, 34.0),
    ('a list above a footer', true, save, 0.0),
    ('a content that the sheet scrolls', false, null, 0.0),
  ]) {
    testWidgets('bottom-sheet/overlay: $name gets the safe area of the window', (tester) async {
      late MediaQueryData media;
      await tester.openSheet(
        opener(
          (_) => MonoSheet(
            title: 'File',
            scrolls: !isList,
            footer: footer,
            child: Builder(
              builder: (context) {
                media = MediaQuery.of(context);
                return isList ? ListView(children: const [Rows(count: 4)]) : const Rows(count: 4);
              },
            ),
          ),
        ),
        around: const Around(padding: EdgeInsets.only(top: 47, bottom: 34)),
      );
      expect(media.padding, EdgeInsets.only(bottom: left));
      // An action bar in the content measures its distance from the edge of the window, thus it needs the real safe area.
      expect(media.viewPadding, const EdgeInsets.only(bottom: 34));
    });
  }

  group('bottom-sheet/nested-scroll: a MonoList.builder', () {
    MonoSheet orders(int count) => MonoSheet(
      title: 'Orders',
      scrolls: false,
      child: MonoList.builder(
        label: 'Orders',
        itemCount: count,
        idOf: (index) => index,
        itemBuilder: (_, index) => MonoListRow.link(title: 'Order $index', onPressed: () {}),
      ),
    );
    const safe = Around(padding: EdgeInsets.only(top: 47, bottom: 34));

    testWidgets('with some rows gives its height to the sheet, and its last row is above the safe area', (
      tester,
    ) async {
      await tester.openSheet(opener((_) => orders(3)), around: safe);
      final last = tester.getRect(find.byType(MonoListRow).last);
      expect(last.bottom, 844 - 34);
      expect(tester.sheetX, headerHeight + 3 * last.height + 34);
    });

    testWidgets('bottom-sheet/short-content: that becomes shorter or longer changes the height of the sheet', (
      tester,
    ) async {
      final count = ValueNotifier(4);
      addTearDown(count.dispose);
      await tester.openSheet(
        opener((_) => ValueListenableBuilder(valueListenable: count, builder: (_, value, _) => orders(value))),
        around: safe,
      );
      final row = tester.getSize(find.byType(MonoListRow).first).height;
      for (final value in [4, 2, 1, 3]) {
        count.value = value;
        await tester.pumpAndSettle();
        expect(tester.sheetX, headerHeight + value * row + 34, reason: '$value rows');
        expect(tester.getRect(find.byType(MonoListRow).last).bottom, 844 - 34);
      }
    });

    testWidgets('with many rows moves the sheet to Full, and then it scrolls', (tester) async {
      await tester.openSheet(opener((_) => orders(30)), around: safe);
      expect(tester.sheetX, half);
      await tester.dragBy(tester.getCenter(find.text('Order 2')), [-40, -300, -100]);
      await tester.pumpAndSettle();
      expect(tester.sheetX, 844 - 47 - 16);
      expect(find.text('Order 0').hitTestable(), findsNothing);
      await tester.dragBy(tester.getCenter(find.text('Order 8')), [-40, -800, -800, -800]);
      await tester.pumpAndSettle();
      expect(find.text('Order 29').hitTestable(), findsOneWidget);
      expect(tester.getRect(find.byType(MonoListRow).last).bottom, 844 - 34);
    });
  });

  for (final (name, void Function(BuildContext context) open) in [
    (
      'MonoSheet',
      (BuildContext context) => showMonoSheet<void>(
        context: context,
        builder: (_) => const MonoSheet(title: 'File', padding: space, child: content),
      ),
    ),
    (
      'showMonoSheet',
      (BuildContext context) =>
          showMonoSheet<void>(context: context, title: 'File', padding: space, builder: (_) => content),
    ),
  ]) {
    testWidgets('bottom-sheet/surface: the space around the content of $name', (tester) async {
      await tester.openSheet(button('Open', open));
      final top = tester.getRect(find.byType(SheetHeader)).bottom;
      final place = tester.getRect(find.byWidget(content));
      expect((place.left, place.top - top, 390 - place.right, 844 - place.bottom), (30, 20, 10, 40));
    });
  }

  testWidgets('bottom-sheet/surface: the space around the content of a persistent sheet', (tester) async {
    await tester.pumpMono(
      const MonoPersistentSheet(title: 'File', padding: space, content: content, child: SizedBox()),
      alignment: null,
    );
    final top = tester.getRect(find.byType(SheetHeader)).bottom;
    final place = tester.getRect(find.byWidget(content));
    expect((place.left, place.top - top, 390 - place.right), (30, 20, 10));
  });

  group('bottom-sheet/name: a clear error', () {
    Future<Object?> open(
      WidgetTester tester,
      WidgetBuilder builder, {
      String? title,
      WidgetBuilder? footerBuilder,
    }) async {
      Object? error;
      await tester.pumpMono(
        button('Open', (context) {
          try {
            unawaited(
              showMonoSheet<void>(context: context, title: title, footerBuilder: footerBuilder, builder: builder),
            );
          } on AssertionError catch (e) {
            error = e;
          }
        }),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      return error ?? tester.takeException();
    }

    testWidgets('for a builder with no MonoSheet', (tester) async {
      final error = await open(tester, (_) => const Text('Content'));
      expect('$error', contains('built no MonoSheet'));
      expect('$error', contains('give a title to showMonoSheet'));
    });

    testWidgets('for a footer with no title', (tester) async {
      final error = await open(tester, (_) => const Order(), footerBuilder: (_) => save);
      expect('$error', contains('With no title, the builder gives a MonoSheet'));
    });

    testWidgets('for a title and a MonoSheet', (tester) async {
      final error = await open(tester, (_) => const Order(), title: 'Options');
      expect('$error', contains('do not give a title to showMonoSheet'));
    });

    testWidgets('for an empty title', (tester) async {
      expect('${await open(tester, (_) => const Order(), title: ' ')}', contains('A sheet needs a title'));
      final error = await open(tester, (_) => const MonoSheet(title: ' ', child: Text('Content')));
      expect('$error', contains('A sheet needs a title'));
    });

    testWidgets('for a MonoSheet out of a sheet', (tester) async {
      await tester.pumpMono(const MonoSheet(title: 'Options', child: Text('Content')));
      expect('${tester.takeException()}', contains('use a MonoPersistentSheet'));
    });
  });
}

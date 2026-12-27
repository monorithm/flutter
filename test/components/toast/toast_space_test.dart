import 'dart:async';

// The pages and the controls of an app are often from Material or Cupertino.
// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart' show CupertinoPageScaffold;
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    show FloatingActionButton, FloatingActionButtonLocation, Icons, MaterialApp, MaterialPageRoute, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/common_tests.dart';
import 'toast_tester.dart';

/// The distance between a toast and a control, or an edge of the window.
const double _margin = 16;

/// A phone with safe areas.
final Around _safePhone = phone.copyWith(padding: const EdgeInsets.only(top: 47, bottom: 34));

final Finder _add = find.byType(FloatingActionButton);

Rect _toast(WidgetTester tester) => tester.getRect(surface);

/// A page of Material with a round button in the corner.
Widget _page({
  Key? key,
  VoidCallback? onAdd,
  bool hasAdd = true,
  Widget? bar,
  FloatingActionButtonLocation location = FloatingActionButtonLocation.endFloat,
}) => Scaffold(
  key: key ?? pageKey,
  body: const SizedBox.expand(),
  bottomNavigationBar: bar,
  floatingActionButtonLocation: location,
  floatingActionButton: hasAdd
      ? MonoToastSpace(
          child: FloatingActionButton(heroTag: null, onPressed: onAdd ?? () {}, child: const Icon(Icons.add)),
        )
      : null,
);

void main() {
  testWidgets('a toast shows above a round button in the corner, and the button operates', (tester) async {
    for (final around in [phone, _safePhone, desktop, _safePhone.copyWith(direction: TextDirection.rtl)]) {
      await tester.pumpWidget(const SizedBox());
      var presses = 0;
      await page(
        tester,
        around: around,
        child: _page(onAdd: () => presses++),
      );
      final button = tester.getRect(_add);
      toasts().show(title: 'Product hidden', action: undo);
      await tester.pump();
      expect(_toast(tester).bottom, lessThanOrEqualTo(button.top), reason: 'It comes in above the button. $around');
      await tester.pumpAndSettle();
      expect(_toast(tester).bottom, moreOrLessEquals(button.top - _margin), reason: '$around');
      await tester.tapAt(button.center);
      expect(presses, 1);
    }
  });

  testWidgets('a toast shows above a bar of the app, also with a safe area and an open keyboard', (tester) async {
    const bar = MonoToastSpace(
      child: SafeArea(
        child: SizedBox(key: ValueKey('player'), height: 56, width: double.infinity),
      ),
    );
    await page(
      tester,
      around: _safePhone,
      child: _page(hasAdd: false, bar: bar),
    );
    await show(tester, action: undo);
    final player = tester.getRect(find.byKey(const ValueKey('player')));
    expect(player.top, 844 - 34 - 56);
    expect(_toast(tester).bottom, moreOrLessEquals(player.top - _margin));
    // The keyboard is in front of the bar.
    await page(
      tester,
      around: _safePhone.copyWith(keyboard: 336),
      child: _page(hasAdd: false, bar: bar),
    );
    await tester.pumpAndSettle();
    expect(_toast(tester).bottom, moreOrLessEquals(844 - 336 - _margin), reason: 'toast/position-keyboard');
    // The page of Material moves its button above the keyboard.
    await page(tester, around: _safePhone.copyWith(keyboard: 336), child: _page());
    await tester.pumpAndSettle();
    expect(tester.getRect(_add).bottom, lessThan(844 - 336));
    expect(_toast(tester).bottom, moreOrLessEquals(tester.getRect(_add).top - _margin));
  });

  testWidgets('a control next to the toasts does not move them', (tester) async {
    await page(tester, child: _page(location: FloatingActionButtonLocation.startFloat));
    await show(tester, action: undo);
    expect(_toast(tester).bottomRight, const Offset(1280 - _margin, 800 - _margin));
  });

  testWidgets('the space goes away with the control, and below a full page', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    Future<void> build({bool hasAdd = true}) => tester.pumpMono(
      _page(hasAdd: hasAdd),
      around: phone,
      alignment: null,
      navigatorKey: navigatorKey,
    );
    await build();
    await show(tester, action: undo);
    final high = _toast(tester);
    expect(high.bottom, moreOrLessEquals(tester.getRect(_add).top - _margin));

    unawaited(
      navigatorKey.currentState!.push(MonoPageRoute<void>(builder: (_) => _page(key: const Key('two'), hasAdd: false))),
    );
    await tester.pumpAndSettle();
    expect(_toast(tester).bottom, 844 - _margin);
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(_toast(tester), high);

    await build(hasAdd: false);
    await tester.pumpAndSettle();
    expect(_add, findsNothing);
    expect(_toast(tester).bottom, 844 - _margin);
  });

  testWidgets('in an app of Material with a MonoRoot, a toast shows above the button of the current page', (
    tester,
  ) async {
    tester.view
      ..physicalSize = Windows.phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MonoRoot(child: child!),
        home: _page(),
      ),
    );
    final navigator = Navigator.of(pageKey.currentContext!);
    toasts().show(title: 'Product hidden', action: undo);
    await tester.pump();
    expect(_toast(tester).bottom, lessThanOrEqualTo(tester.getRect(_add).top));
    await tester.pumpAndSettle();
    final high = _toast(tester);
    expect(high.bottom, moreOrLessEquals(tester.getRect(_add).top - _margin));
    unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => _page(key: const Key('two'), hasAdd: false))));
    await tester.pumpAndSettle();
    expect(_toast(tester).bottom, 844 - _margin);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(_toast(tester), high);
  });

  testWidgets('a control with no size, and an app with no toasts, need no space', (tester) async {
    await page(
      tester,
      around: phone,
      child: Align(
        key: pageKey,
        child: const MonoToastSpace(child: SizedBox.shrink()),
      ),
    );
    await show(tester, action: undo);
    expect(_toast(tester).bottom, 844 - _margin);
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: MonoToastSpace(child: Text('A bar')),
      ),
    );
    expect(find.text('A bar'), findsOneWidget);
  });

  // These pages end above the keyboard, and tell their content nothing about it.
  for (final (kind, scaffold) in <(String, Widget Function(Widget body))>[
    ('a Scaffold', (body) => Scaffold(key: pageKey, body: body)),
    ('a CupertinoPageScaffold', (body) => CupertinoPageScaffold(key: pageKey, child: body)),
  ]) {
    for (final (part, control, body) in <(String, Finder, Widget)>[
      (
        'MonoActionBarView',
        find.widgetWithText(MonoButton, 'Save'),
        MonoActionBarView(
          bar: MonoActionBar(
            primary: MonoButton(onPressed: () {}, child: const Text('Save')),
          ),
          child: const SizedBox(height: 1200),
        ),
      ),
      (
        'MonoForm',
        find.widgetWithText(MonoButton, 'Save'),
        MonoForm(
          submitLabel: 'Save',
          onSubmit: (_) => null,
          children: const [MonoTextField(label: 'Name', name: 'name')],
        ),
      ),
      (
        'MonoPageBody',
        find.widgetWithText(MonoButton, 'Save'),
        MonoPageBody(
          actionBar: MonoActionBar(
            primary: MonoButton(onPressed: () {}, child: const Text('Save')),
          ),
          child: const SizedBox(height: 1200),
        ),
      ),
      (
        'MonoComposer in a MonoToastSpace',
        find.byType(MonoComposer),
        Column(
          children: [
            const Expanded(child: SizedBox.expand()),
            MonoToastSpace(
              child: MonoComposer(label: 'Write a message', onSend: (_) {}),
            ),
          ],
        ),
      ),
    ]) {
      testWidgets('in $kind, a toast shows above $part, also while the keyboard opens and closes', (tester) async {
        Future<void> look(double keyboard) async {
          await page(
            tester,
            around: _safePhone.copyWith(keyboard: keyboard),
            child: scaffold(body),
          );
          await tester.pumpAndSettle();
          final place = tester.getRect(control);
          expect(place.bottom, lessThanOrEqualTo(844 - keyboard));
          expect(_toast(tester).bottom, lessThanOrEqualTo(place.top), reason: 'keyboard: $keyboard');
          expect(_toast(tester).bottom, greaterThan(place.top - 60), reason: 'keyboard: $keyboard');
        }

        await page(tester, around: _safePhone.copyWith(keyboard: 300), child: scaffold(body));
        await tester.pumpAndSettle();
        await show(tester, action: undo);
        await look(300);
        await look(0);
        await look(300);
      });
    }
  }
}

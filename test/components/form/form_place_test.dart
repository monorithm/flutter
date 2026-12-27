import 'dart:async';
import 'dart:math' as math;

// An app of Material uses the parts of the package too, see the README.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show Dialog, MaterialApp, showDialog;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart' show MonoRoot;
import 'package:monorithm_ui/src/components/address_field/address_field.dart';
import 'package:monorithm_ui/src/components/app_shell/page_body.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/bottom_sheet.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_header.dart';
import 'package:monorithm_ui/src/components/form/form.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import '../address_field/address_samples.dart' show ghana;
import 'form_tester.dart';

const _windows = [
  Around(padding: EdgeInsets.only(top: 47, bottom: 34)),
  Around(size: Size(740, 800)),
  Around(size: Size(768, 1024), padding: EdgeInsets.only(top: 24, bottom: 20)),
  Around(size: Windows.desktop, density: MonoDensity.pointer),
];

/// The place of a form tells if the form scrolls by itself, with no parameter.
void main() {
  Widget form({int fields = 3, bool? scrolls, Key? key, EdgeInsetsGeometry? padding}) => MonoForm(
    key: key,
    scrolls: scrolls,
    padding: padding,
    onSubmit: (_) => null,
    children: [for (var i = 0; i < fields; i++) MonoTextField(label: 'Field $i', name: '$i', validator: need)],
  );

  /// The scroll of the form itself, or null.
  ScrollPosition? scrollOf(WidgetTester tester) => tester
      .stateList<ScrollableState>(find.descendant(of: find.byType(MonoForm), matching: find.byType(Scrollable)))
      .where((scroll) => scroll.widget.axis == Axis.vertical)
      .firstOrNull
      ?.position;

  /// The distance from the last field to the primary action.
  double gap(WidgetTester tester, {int fields = 3}) =>
      tester.getRect(save()).top - tester.getRect(entry('Field ${fields - 1}')).bottom;

  /// Shows a page with nothing in it. The result is its place.
  Future<BuildContext> page(WidgetTester tester, Around around) async {
    late BuildContext page;
    await show(
      tester,
      Builder(
        builder: (context) {
          page = context;
          return const SizedBox.expand();
        },
      ),
      around: around,
    );
    return page;
  }

  /// The keyboard of the phone or of the tablet opens in one step, for the field with this number.
  Future<void> openKeyboard(WidgetTester tester, int field) async {
    await tester.showKeyboard(entry('Field $field'));
    tester.view
      ..viewInsets = const FakeViewPadding(bottom: 336)
      ..padding = const FakeViewPadding(top: 47);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getRect(entry('Field $field')).bottom, lessThan(tester.view.physicalSize.height - 336));
  }

  for (final around in _windows) {
    final Size(:width, :height) = around.size;
    final isTouch = around.density == MonoDensity.touch;
    final isPhone = width < 768;
    final end = height - around.padding.bottom;

    group('${width.round()} x ${height.round()}:', () {
      testWidgets('form/actions-phone form/actions: in a sheet, the sheet scrolls the fields and the actions', (
        tester,
      ) async {
        final place = await page(tester, around);
        unawaited(
          showMonoSheet<void>(
            context: place,
            title: 'Address',
            initialSnap: MonoSheetSnap.full,
            builder: (_) => form(),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(scrollOf(tester), isNull, reason: 'Correct in the first frame');
        await tester.pumpAndSettle();
        expect(gap(tester), inInclusiveRange(20, 60));
        if (isTouch) {
          expect(tester.getRect(save()).bottom, closeTo(end - 16, 1), reason: 'There is no empty space at the end');
        }
        await tester.tap(save());
        await tester.pumpAndSettle();
        expect(onSummary(), isTrue);
        expect(find.text('Correct 3 fields to continue').hitTestable(), findsOneWidget);
        if (!isTouch) return;
        await openKeyboard(tester, 2);
        await tester.ensureVisible(save());
        await tester.pumpAndSettle();
        expect(save().hitTestable(), findsOneWidget);
        expect(tester.getRect(save()).bottom, lessThanOrEqualTo(height - 336 - 15));
      });

      testWidgets('form/actions-phone form/actions: in a sheet that does not scroll, the form scrolls', (tester) async {
        final place = await page(tester, around);
        unawaited(
          showMonoSheet<void>(
            context: place,
            initialSnap: MonoSheetSnap.full,
            builder: (_) => MonoSheet(title: 'Address', scrolls: false, child: form(fields: 20)),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final scroll = scrollOf(tester)!;
        expect(scroll.maxScrollExtent, greaterThan(400));
        if (isPhone) {
          expect(tester.getRect(save()).bottom, end - 16, reason: 'At the bottom edge of the sheet');
        } else {
          scroll.jumpTo(scroll.maxScrollExtent);
          await tester.pumpAndSettle();
          expect(tester.getRect(save()).bottom, closeTo(end - 16, 1), reason: 'At the end of the fields');
        }
        if (!isTouch) return;
        await openKeyboard(tester, 19);
        scroll.jumpTo(scroll.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(tester.getRect(save()).bottom, closeTo(height - 336 - 16, 1));
      });

      testWidgets('form/column: in a sheet and in a dialog, the form has the full width', (tester) async {
        final place = await page(tester, around);
        Widget dialog(Widget form) => Center(
          child: SizedBox(key: const ValueKey('dialog'), width: math.min(700, width - 32), height: 600, child: form),
        );
        final places = <(double, Finder, VoidCallback)>[
          (
            16,
            find.byType(SheetHeader),
            () => showMonoSheet<void>(
              context: place,
              title: 'Address',
              initialSnap: MonoSheetSnap.full,
              builder: (_) => form(),
            ),
          ),
          (
            16,
            find.byType(SheetHeader),
            () => showMonoSheet<void>(
              context: place,
              initialSnap: MonoSheetSnap.full,
              builder: (_) => MonoSheet(title: 'Address', scrolls: false, child: form(fields: 20)),
            ),
          ),
          (
            0,
            find.byKey(const ValueKey('dialog')),
            () => showGeneralDialog<void>(context: place, pageBuilder: (_, _, _) => dialog(form(fields: 20))),
          ),
        ];
        for (final (margin, surface, open) in places) {
          open();
          await tester.pumpAndSettle();
          final Rect(:left, :right) = tester.getRect(surface);
          final field = tester.getRect(find.byType(MonoTextField).first);
          expect([field.left - left, right - field.right], [margin, margin]);
          final action = tester.getRect(save());
          expect(right - action.right, margin);
          if (isPhone) expect(action.left - left, margin);
          Navigator.pop(place);
          await tester.pumpAndSettle();
        }
      });

      testWidgets('form/column: a sheet that does not scroll gives no margin, thus the form has the one of a sheet', (
        tester,
      ) async {
        final place = await page(tester, around);
        for (final direction in TextDirection.values) {
          for (final (padding, expected) in const [
            (null, EdgeInsetsDirectional.fromSTEB(16, 8, 16, 16)),
            (EdgeInsetsDirectional.fromSTEB(4, 0, 30, 0), EdgeInsetsDirectional.fromSTEB(4, 0, 30, 0)),
          ]) {
            unawaited(
              showMonoSheet<void>(
                context: place,
                initialSnap: MonoSheetSnap.full,
                builder: (_) => Directionality(
                  textDirection: direction,
                  child: MonoSheet(
                    title: 'Address',
                    scrolls: false,
                    child: form(fields: 20, padding: padding),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final margin = expected.resolve(direction);
            final header = tester.getRect(find.byType(SheetHeader));
            final field = tester.getRect(find.byType(MonoTextField).first);
            expect(field.topLeft - header.bottomLeft, margin.topLeft);
            expect(header.right - field.right, margin.right);
            final scroll = scrollOf(tester)!;
            scroll.jumpTo(scroll.maxScrollExtent);
            await tester.pumpAndSettle();
            final action = tester.getRect(save());
            expect(
              direction == TextDirection.ltr ? header.right - action.right : action.left - header.left,
              direction == TextDirection.ltr ? margin.right : margin.left,
            );
            // On a phone, the bar at the bottom edge has its own space.
            expect(action.bottom, end - (isPhone ? 16 : margin.bottom));
            Navigator.pop(place);
            await tester.pumpAndSettle();
          }
        }
      });

      testWidgets('form/column: in a MonoPageBody, the page scrolls the fields and the actions', (tester) async {
        await show(
          tester,
          MonoPageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 100),
                form(fields: 20),
                const SizedBox(height: 40, child: Text('End')),
              ],
            ),
          ),
          around: around,
          settle: false,
        );
        expect(tester.takeException(), isNull);
        expect(scrollOf(tester), isNull, reason: 'Correct in the first frame');
        expect(gap(tester, fields: 20), inInclusiveRange(20, 60));
        await tester.pumpAndSettle();
        await tester.ensureVisible(save());
        await tester.pumpAndSettle();
        await tester.tap(save());
        await tester.pumpAndSettle();
        expect(onSummary(), isTrue);
        expect(find.text('Correct 20 fields to continue').hitTestable(), findsOneWidget);
      });

      testWidgets('form/actions-phone form/actions: alone in a page, the form scrolls', (tester) async {
        await show(tester, form(fields: 20), around: around, settle: false);
        expect(tester.takeException(), isNull);
        final scroll = scrollOf(tester)!;
        await tester.pumpAndSettle();
        expect(scroll.maxScrollExtent, greaterThan(400));
        final bottom = tester.getRect(save()).bottom;
        isPhone ? expect(bottom, end - 16) : expect(bottom, greaterThan(height));
        await tester.enterText(entry('Field 0'), 'Sam');
        await tester.pumpAndSettle();
        scroll.jumpTo(scroll.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(save().hitTestable(), findsOneWidget);
      });

      for (final padding in const [
        EdgeInsets.all(16),
        EdgeInsetsDirectional.only(start: 32, end: 8, top: 20, bottom: 40),
      ]) {
        testWidgets('form/actions-phone form/actions: the actions are in line with the fields, $padding', (
          tester,
        ) async {
          for (final direction in TextDirection.values) {
            for (final inScrollView in [false, true]) {
              final child = form(fields: 20, padding: padding);
              await show(
                tester,
                inScrollView ? SingleChildScrollView(child: child) : child,
                around: around.copyWith(direction: direction),
              );
              final space = padding.resolve(direction);
              final field = tester.getRect(find.byType(MonoTextField).first);
              expect(
                field.topLeft,
                Offset(direction == TextDirection.ltr ? space.left : width - space.right - field.width, space.top),
              );
              expect(field.width, math.min(560, width - space.horizontal));
              final action = tester.getRect(save());
              expect(direction == TextDirection.ltr ? action.right - field.right : action.left - field.left, 0);
              if (isPhone) expect(action.width, field.width);
              if (isPhone && !inScrollView) expect(action.bottom, end - 16);
            }
          }
        });
      }
    });
  }

  group('a place that its scroll view does not tell:', () {
    final limited = <String, Widget Function(Widget form)>{
      'a page of a vertical PageView': (form) => PageView(scrollDirection: Axis.vertical, children: [form]),
      'the rest of a CustomScrollView': (form) => CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
          SliverFillRemaining(child: form),
        ],
      ),
      'the body of a NestedScrollView': (form) => NestedScrollView(
        headerSliverBuilder: (_, _) => const [SliverToBoxAdapter(child: SizedBox(height: 80))],
        body: form,
      ),
      'a box with a height in a scroll view': (form) =>
          SingleChildScrollView(child: SizedBox(height: 400, child: form)),
      'a navigator with a height in a scroll view': (form) => SingleChildScrollView(
        child: SizedBox(
          height: 400,
          child: Navigator(onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (_, _, _) => form)),
        ),
      ),
    };
    for (final around in [const Around(), computer.copyWith(size: Windows.desktop)]) {
      for (final MapEntry(key: name, value: build) in limited.entries) {
        testWidgets('form/column: in $name, the form scrolls, ${around.density.name}', (tester) async {
          await show(tester, build(form(fields: 20)), around: around);
          expect(tester.takeException(), isNull);
          final scroll = scrollOf(tester)!;
          expect(scroll.maxScrollExtent, greaterThan(400));
          scroll.jumpTo(scroll.maxScrollExtent);
          await tester.pumpAndSettle();
          await tester.tap(save());
          await tester.pumpAndSettle();
          expect(onSummary(), isTrue);
          expect(find.text('Correct 20 fields to continue').hitTestable(), findsOneWidget);
        });
      }

      testWidgets('form/column: in a column with no scroll view, the form does not scroll, ${around.density.name}', (
        tester,
      ) async {
        await show(tester, Column(children: [form(), const Text('Below')]), around: around);
        expect(tester.takeException(), isNull);
        expect(scrollOf(tester), isNull);
        expect(gap(tester), inInclusiveRange(20, 60));
        expect(tester.getRect(find.text('Below')).top, greaterThanOrEqualTo(tester.getRect(save()).bottom));
        await tester.enterText(entry('Field 0'), 'Sam');
        await tester.pumpAndSettle();
        expect(textOf(tester, 'Field 0'), 'Sam');
      });
    }

    testWidgets('form/column: a page that measures its content, and has a part at its bottom edge', (tester) async {
      await show(
        tester,
        LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(child: Column(children: [form(), const Spacer(), const Text('Below')])),
            ),
          ),
        ),
        around: const Around(),
      );
      expect(tester.takeException(), isNull);
      expect(gap(tester), inInclusiveRange(20, 60));
      expect(tester.getRect(find.text('Below')).bottom, 844);
    });

    testWidgets('form/actions-phone: the text and the focus stay when the form goes to a different place', (
      tester,
    ) async {
      final key = GlobalKey();
      Future<void> at(Widget Function(Widget form) build) async {
        await show(tester, build(form(key: key, fields: 12)), around: const Around());
        expect(tester.takeException(), isNull);
        expect(textOf(tester, 'Field 1'), 'Sam');
        expect(hasFocus(find.widgetWithText(MonoTextField, 'Field 1')), isTrue);
      }

      await show(tester, form(key: key, fields: 12), around: const Around());
      await tester.enterText(entry('Field 1'), 'Sam');
      await tester.pumpAndSettle();
      await at((form) => SingleChildScrollView(child: Column(children: [form])));
      expect(scrollOf(tester), isNull);
      await at((form) => Column(children: [Expanded(child: form)]));
      expect(scrollOf(tester), isNotNull);
      await at((form) => SingleChildScrollView(child: SizedBox(height: 500, child: form)));
      expect(scrollOf(tester), isNotNull);
      await at((form) => SingleChildScrollView(child: form));
      expect(scrollOf(tester), isNull);
    });
  });

  group('the app decides:', () {
    testWidgets('form/column: with scrolls: false, a form in a page does not scroll', (tester) async {
      await show(tester, form(scrolls: false), around: const Around());
      expect(scrollOf(tester), isNull);
      expect(gap(tester), inInclusiveRange(20, 60));
    });

    for (final around in [const Around(), computer]) {
      testWidgets('with scrolls: true in a scroll view, one error tells what to do, ${around.density.name}', (
        tester,
      ) async {
        await show(
          tester,
          SingleChildScrollView(child: Column(children: [form(scrolls: true)])),
          around: around,
        );
        final error = tester.takeException();
        expect(error, isFlutterError);
        expect(error.toString(), contains('MonoForm.scrolls'));
        // The user still sees the form.
        await tester.enterText(entry('Field 0'), 'Sam');
        await tester.tap(save());
        await tester.pumpAndSettle();
        expect(onSummary(), isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('padding is the space around the fields in each place', (tester) async {
      for (final inScrollView in [false, true]) {
        final child = form(padding: const EdgeInsetsDirectional.only(top: 20, start: 8));
        await show(tester, inScrollView ? SingleChildScrollView(child: child) : child, around: const Around());
        expect(tester.getRect(find.byType(MonoTextField).first).topLeft, const Offset(8, 20));
      }
    });
  });

  group('form/column: in a dialog of Flutter,', () {
    Future<void> open(WidgetTester tester, WidgetBuilder dialog) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(1280, 800);
      addTearDown(tester.view.reset);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          builder: (context, child) => MonoRoot(child: child!),
          home: const SizedBox(),
        ),
      );
      unawaited(showDialog<void>(context: navigator.currentContext!, builder: dialog));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    MonoForm form({EdgeInsetsGeometry? padding}) => MonoForm(
      padding: padding,
      onSubmit: (_) => null,
      children: const [MonoTextField(label: 'Name', name: 'name')],
    );

    double fieldWidth(WidgetTester tester) => tester.getSize(find.byType(MonoTextField)).width;

    testWidgets('the fields are 560 px wide, and the dialog has the width of the form', (tester) async {
      await open(tester, (_) => Dialog(child: form()));
      expect(fieldWidth(tester), 560);
      expect(tester.getRect(find.byType(MonoForm)).center.dx, 640);
      expect(tester.getSize(find.byType(MonoForm)).width, 560);
    });

    testWidgets('the space of the form comes around the 560 px', (tester) async {
      await open(tester, (_) => Dialog(child: form(padding: const EdgeInsets.all(24))));
      expect((fieldWidth(tester), tester.getSize(find.byType(MonoForm)).width), (560, 608));
    });

    testWidgets('a fixed width wins', (tester) async {
      await open(tester, (_) => Dialog(child: SizedBox(width: 700, child: form())));
      expect(fieldWidth(tester), 700);
    });

    testWidgets('an address has the same limit', (tester) async {
      await open(
        tester,
        (_) => Dialog(
          child: SingleChildScrollView(
            child: MonoAddressField(label: 'Address', formats: [ghana]),
          ),
        ),
      );
      expect(tester.getSize(find.byType(MonoAddressField)).width, 560);
    });
  });
}

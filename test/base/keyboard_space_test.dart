import 'dart:math' as math;

import 'package:flutter/foundation.dart';
// The builder of an app with Material.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';
import 'package:monorithm_ui/src/base/bottom_edge.dart';
import 'package:monorithm_ui/src/base/keyboard_bar.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/editor_text.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/toolbar.dart';

import '../common/common_tests.dart';
import '../components/rich_text_editor/typing.dart';
import '../components/toast/toast_tester.dart' show surface;

/// The windows, with the height of the keyboard and the safe areas.
const Map<String, Around> _windows = {
  'a phone': Around(keyboard: 336, padding: EdgeInsets.only(top: 47, bottom: 34)),
  'a phone in landscape': Around(
    size: Windows.landscape,
    keyboard: 200,
    padding: EdgeInsets.only(left: 47, right: 47, bottom: 21),
  ),
  'a tablet': Around(size: Windows.tablet, keyboard: 350, padding: EdgeInsets.only(top: 24, bottom: 20)),
};

const _phones = TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android});
const _iphone = TargetPlatformVariant({TargetPlatform.iOS});

final _save = MonoButton(onPressed: () {}, child: const Text('Save'));

/// The fields of a page, with a number, a text, and a text with formats.
List<Widget> _fields({double before = 900}) => [
  SizedBox(height: before),
  const MonoTextField(label: 'Price', type: MonoTextFieldType.amount, textInputAction: TextInputAction.next),
  const MonoTextField(label: 'Note'),
  const MonoRichTextEditor(label: 'Text', initialValue: 'one'),
  const SizedBox(height: 40),
];

Widget _column(List<Widget> children) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children);

Widget _shell(Widget child) => MonoAppShell(
  label: 'Main',
  groups: [
    MonoDestinationGroup(
      label: 'Sell',
      destinations: [
        for (final label in ['Shop', 'Orders', 'Account'])
          MonoDestination(label: label, icon: const MonoIcon(MonoIcons.box)),
      ],
    ),
  ],
  currentIndex: 0,
  onSelected: (_) {},
  header: const MonoAppBar.header(start: MonoAppShellToggle(), child: Text('Sample shop')),
  builder: (context, index) => child,
);

/// The pages. Each one has the control Save at its end.
final Map<String, Widget Function()> _pages = {
  'a page body': () => MonoPageBody(child: _column([..._fields(), _save])),
  'a form': () => MonoForm(onSubmit: (_) async => null, children: _fields()),
  'the actions at the bottom edge': () => MonoActionBarView(
    bar: MonoActionBar(primary: _save),
    child: _column(_fields()),
  ),
  'a sheet': () => Builder(
    builder: (context) => Center(
      child: MonoButton(
        onPressed: () => showMonoSheet<void>(
          context: context,
          title: 'Edit the product',
          builder: (_) => _column([..._fields(before: 20), _save]),
        ),
        child: const Text('Open'),
      ),
    ),
  ),
  'an app shell': () => _shell(MonoPageBody(child: _column([..._fields(), _save]))),
};

/// The bar with Next or Done.
Finder get _key => find.byWidgetPredicate((widget) => widget is Text && ['Next', 'Done'].contains(widget.data));

extension on WidgetTester {
  /// The bar above the keyboard, or null.
  Rect? get bar {
    final toolbar = find.byType(EditorToolbar);
    final isAbove = toolbar.evaluate().isNotEmpty && widget<EditorToolbar>(toolbar).place == ToolbarPlace.keyboard;
    if (isAbove) return getRect(toolbar);
    if (_key.evaluate().isEmpty) return null;
    return getRect(find.ancestor(of: _key, matching: find.byType(TextFieldTapRegion)).first);
  }

  FocusNode focusOf(String label) => label == 'Text'
      ? widget<EditorText>(find.byType(EditorText)).focusNode
      : widget<EditableText>(
          find.descendant(of: find.widgetWithText(MonoTextField, label), matching: find.byType(EditableText)),
        ).focusNode;

  /// The place where the user writes: the field with its label, or the line of the caret in a text with formats.
  Rect written(String label) => label == 'Text'
      ? MatrixUtils.transformRect(prose.getTransformTo(null), editor.caretLine)
      : getRect(find.widgetWithText(MonoTextField, label));

  ScrollPosition get page => Scrollable.of(element(find.widgetWithText(MonoTextField, 'Note'))).position;

  /// The insets of the keyboard at the place of [finder].
  double insetsAt(Finder finder) => MediaQuery.viewInsetsOf(element(finder)).bottom;

  /// Opens or closes the keyboard.
  void openKeyboard(double height, [EdgeInsets padding = EdgeInsets.zero]) => view
    ..viewInsets = FakeViewPadding(bottom: height)
    ..padding = FakeViewPadding(
      left: padding.left,
      right: padding.right,
      top: padding.top,
      bottom: height > 0 ? 0 : padding.bottom,
    );

  /// The movement of the top edge of [finder] in each of the next [frames].
  Future<List<double>> movesOf(Finder finder, {int frames = 40}) async {
    final moves = <double>[];
    for (var i = 0; i < frames; i++) {
      final before = getRect(finder).top;
      await pump(const Duration(milliseconds: 16));
      moves.add(getRect(finder).top - before);
    }
    return moves;
  }
}

void main() {
  for (final MapEntry(key: name, value: page) in _pages.entries) {
    group('$name:', () {
      for (final MapEntry(key: window, value: around) in _windows.entries) {
        testWidgets('a bar above the keyboard covers nothing at the end of the page: $window', (tester) async {
          final keyboard = around.keyboard, top = around.size.height - keyboard;
          await tester.pumpMono(page(), alignment: null, around: around.copyWith(keyboard: 0));
          if (find.text('Open').evaluate().isNotEmpty) {
            await tester.tap(find.text('Open'));
            await tester.pumpAndSettle();
          }
          final isIphone = defaultTargetPlatform == TargetPlatform.iOS;
          final atEnd = <String, double>{};
          for (final (field, hasBar) in [
            ('Price', isIphone),
            ('Note', false),
            // In a narrow window, the text with formats opens a screen with its own toolbar.
            if (around.size.width >= 768) ('Text', true),
          ]) {
            // The keyboard opens after the focus.
            tester.focusOf(field).requestFocus();
            await tester.pumpAndSettle();
            tester.openKeyboard(keyboard, around.padding);
            await tester.pumpAndSettle();
            final bar = tester.bar;
            expect(bar != null, hasBar, reason: field);
            if (bar != null) expect(bar.bottom, top, reason: 'The bar is directly above the keyboard');
            expect(tester.insetsAt(find.text(field)), keyboard + (bar?.height ?? 0));
            expect(tester.focusOf(field).hasFocus, isTrue);
            final free = bar?.top ?? top, written = tester.written(field);
            expect(written.top, greaterThanOrEqualTo(0), reason: '$field: $written, the bar $bar');
            expect(written.bottom, lessThanOrEqualTo(free), reason: '$field: $written, the bar $bar');
            // The end of the page, and the actions of a page that has them at the bottom edge.
            tester.page.jumpTo(tester.page.maxScrollExtent);
            await tester.pumpAndSettle();
            final save = tester.getRect(find.widgetWithText(MonoButton, 'Save'));
            expect(save.bottom, lessThanOrEqualTo(free), reason: '$field: Save $save, the bar $bar');
            atEnd[field] = free - save.bottom;
          }
          // Each bar counts one time: the space at the end of the page is always the same.
          expect(atEnd.values.reduce(math.max) - atEnd.values.reduce(math.min), lessThan(1), reason: '$atEnd');
          // The keyboard closes: the page is as before.
          FocusManager.instance.primaryFocus!.unfocus();
          tester.openKeyboard(0, around.padding);
          await tester.pumpAndSettle();
          expect(tester.bar, isNull);
          expect(tester.insetsAt(find.byType(EditableText).first), 0);
        }, variant: _phones);
      }

      testWidgets('after Next, the page goes to the next field in one direction', (tester) async {
        for (final MapEntry(key: window, value: around) in _windows.entries) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpMono(page(), alignment: null, around: around.copyWith(keyboard: 0));
          if (find.text('Open').evaluate().isNotEmpty) {
            await tester.tap(find.text('Open'));
            await tester.pumpAndSettle();
          }
          tester.focusOf('Price').requestFocus();
          tester.openKeyboard(around.keyboard, around.padding);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Next'));
          final moves = await tester.movesOf(find.widgetWithText(MonoTextField, 'Note'));
          expect(tester.focusOf('Note').hasFocus, isTrue);
          // The space of the bar goes away at the same time.
          final directions = {
            for (final move in moves)
              if (move.abs() > 0.5) move.sign,
          };
          expect(directions.length, lessThan(2), reason: '$window: $moves');
        }
      }, variant: _iphone);
    });
  }

  group('the space of a bar:', () {
    const around = Around(keyboard: 300, padding: EdgeInsets.only(bottom: 34));
    const texts = [
      MonoTextField(label: 'Price', type: MonoTextFieldType.amount, textInputAction: TextInputAction.next),
      MonoTextField(label: 'Count', type: MonoTextFieldType.amount, textInputAction: TextInputAction.next),
      MonoTextField(label: 'Note'),
    ];
    Widget page({double before = 900}) => MonoPageBody(child: _column([SizedBox(height: before), ...texts]));

    testWidgets('it comes in the same frame as the bar', (tester) async {
      await tester.pumpMono(page(before: 40), alignment: null, around: around.copyWith(keyboard: 0));
      final field = find.byType(MonoTextField).first;
      // The focus comes first, then the keyboard comes in.
      tester.focusOf('Price').requestFocus();
      await tester.pumpAndSettle();
      expect((tester.bar, tester.insetsAt(field)), (null, 0));
      for (final keyboard in [20.0, 130.0, 300.0]) {
        tester.openKeyboard(keyboard, around.padding);
        await tester.pump();
        expect(tester.bar!.bottom, 844 - keyboard);
        expect(tester.insetsAt(field), keyboard + tester.bar!.height);
      }
      // The keyboard is open, then the focus comes to the number.
      tester.focusOf('Note').requestFocus();
      await tester.pumpAndSettle();
      expect((tester.bar, tester.insetsAt(field)), (null, 300));
      tester.focusOf('Count').requestFocus();
      await tester.idle();
      await tester.pump();
      expect(tester.insetsAt(field), 300 + tester.bar!.height);
    }, variant: _iphone);

    testWidgets('from one number to the next, nothing moves', (tester) async {
      await tester.pumpMono(page(before: 40), alignment: null, around: around.copyWith(keyboard: 0));
      final field = find.byType(MonoTextField).first;
      tester.focusOf('Price').requestFocus();
      tester.openKeyboard(300, around.padding);
      await tester.pumpAndSettle();
      final insets = tester.insetsAt(field);
      await tester.tap(find.text('Next'));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.insetsAt(field), insets, reason: 'frame $i');
      }
      expect(tester.focusOf('Count').hasFocus, isTrue);
    }, variant: _iphone);

    testWidgets('it goes away in a motion, and the field with the focus does not jump', (tester) async {
      for (final reduced in [false, true]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(page(), alignment: null, around: around.copyWith(keyboard: 0, reducedMotion: reduced));
        tester.focusOf('Count').requestFocus();
        tester.openKeyboard(300, around.padding);
        await tester.pumpAndSettle();
        tester.page.jumpTo(tester.page.maxScrollExtent);
        await tester.pumpAndSettle();
        final height = tester.bar!.height;
        final note = find.widgetWithText(MonoTextField, 'Note');
        await tester.tap(find.text('Next'));
        final moves = await tester.movesOf(note);
        expect(tester.focusOf('Note').hasFocus, isTrue);
        expect(moves.fold<double>(0, (all, move) => all + move), closeTo(height, 0.5), reason: '$moves');
        expect(moves.every((move) => move >= 0), isTrue, reason: 'The page goes only down: $moves');
        expect(moves.reduce(math.max), reduced ? closeTo(height, 0.5) : lessThan(height / 3), reason: '$moves');
        expect(tester.insetsAt(note), 300);
        // The message, the label, and the margin of the page stay above the keyboard.
        expect(tester.getRect(note).bottom, lessThan(844 - 300));
      }
    }, variant: _iphone);

    // The next keyboard is 26 or 80 px higher, and it comes with the focus or in the middle of the motion.
    for (final (next, wait) in [(326.0, 0), (326.0, 48), (380.0, 0)]) {
      testWidgets('a keyboard of $next px takes the place of the bar, and the actions do not go up first: $wait ms', (
        tester,
      ) async {
        await tester.pumpMono(
          MonoActionBarView(
            bar: MonoActionBar(primary: _save),
            child: _column(texts),
          ),
          alignment: null,
          around: around.copyWith(keyboard: 0),
        );
        tester.focusOf('Count').requestFocus();
        tester.openKeyboard(300, around.padding);
        await tester.pumpAndSettle();
        final save = find.widgetWithText(MonoButton, 'Save');
        final start = tester.getRect(save).top;
        final up = math.max<double>(0, next - 300 - tester.bar!.height);
        await tester.tap(find.text('Next'));
        await tester.pump();
        for (var time = 0; time < wait; time += 16) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        tester.openKeyboard(next, around.padding);
        await tester.pump();
        expect(tester.getRect(save).top, greaterThanOrEqualTo(start - up));
        final moves = await tester.movesOf(save);
        expect(tester.focusOf('Note').hasFocus, isTrue);
        expect(moves.every((move) => move >= 0), isTrue, reason: 'The actions go only down: $moves');
        expect(moves.reduce(math.max), lessThan(15), reason: '$moves');
        expect(tester.insetsAt(save), next);
      }, variant: _iphone);
    }

    testWidgets('the next field stays at its place when only the bar covers it', (tester) async {
      await tester.pumpMono(
        SingleChildScrollView(child: _column([const SizedBox(height: 900), ...texts, const SizedBox(height: 900)])),
        alignment: null,
        around: around.copyWith(keyboard: 0),
      );
      tester.focusOf('Count').requestFocus();
      tester.openKeyboard(300, around.padding);
      await tester.pumpAndSettle();
      final note = find.widgetWithText(MonoTextField, 'Note');
      tester.page.jumpTo(tester.page.pixels + tester.getRect(note).bottom - tester.bar!.top - 20);
      await tester.pumpAndSettle();
      expect(tester.getRect(note).bottom, tester.bar!.top + 20);
      await tester.tap(find.text('Next'));
      final moves = await tester.movesOf(note);
      expect(tester.focusOf('Note').hasFocus, isTrue);
      expect(moves.every((move) => move == 0), isTrue, reason: '$moves');
    }, variant: _iphone);

    testWidgets('it goes away in a motion when the keyboard closes and the focus stays', (tester) async {
      await tester.pumpMono(page(), alignment: null, around: around.copyWith(keyboard: 0));
      tester.focusOf('Count').requestFocus();
      final field = find.byType(MonoTextField).first;
      tester.openKeyboard(300, around.padding);
      await tester.pumpAndSettle();
      tester.openKeyboard(0, around.padding);
      await tester.pump();
      expect(tester.bar, isNull);
      final insets = <double>[tester.insetsAt(field)];
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        insets.add(tester.insetsAt(field));
      }
      expect(insets.first, greaterThan(40));
      expect(insets.last, 0);
      for (var i = 1; i < insets.length; i++) {
        expect(insets[i - 1] - insets[i], inInclusiveRange(0, 15), reason: '$insets');
      }
      tester.openKeyboard(300, around.padding);
      await tester.pump();
      expect(tester.insetsAt(field), 300 + tester.bar!.height);
    }, variant: _iphone);

    testWidgets('it is as high as the bar with a large text, and it follows a new text size', (tester) async {
      for (final textSize in [2.0, 1.0, 3.0]) {
        await tester.pumpMono(page(before: 40), alignment: null, around: around.copyWith(textSize: textSize));
        final field = find.byType(MonoTextField).first;
        tester.focusOf('Price').requestFocus();
        await tester.pumpAndSettle();
        expect(tester.insetsAt(field), 300 + tester.bar!.height, reason: '$textSize');
        expect(tester.bar!.height, textSize == 1 ? 44 : greaterThan(44));
      }
    }, variant: _iphone);

    testWidgets('a toast is above the bar', (tester) async {
      await tester.pumpMono(page(before: 40), alignment: null, around: around);
      tester.focusOf('Price').requestFocus();
      await tester.pumpAndSettle();
      MonoToasts.of(tester.element(find.byType(MonoPageBody))).show(title: 'Saved');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getRect(surface).bottom, tester.bar!.top - 16);
      await tester.pumpMono(const SizedBox());
    }, variant: _iphone);

    testWidgets('the app removes the field, and the app goes away in the middle of the motion', (tester) async {
      await tester.pumpMono(page(before: 40), alignment: null, around: around);
      tester.focusOf('Price').requestFocus();
      await tester.pumpAndSettle();
      expect(tester.bar, isNotNull);
      await tester.pumpMono(const Text('No field'), around: around);
      expect(tester.bar, isNull);
      expect(tester.insetsAt(find.text('No field')), 300);
      await tester.pumpMono(page(before: 40), alignment: null, around: around);
      tester.focusOf('Price').requestFocus();
      await tester.pumpAndSettle();
      tester.focusOf('Note').requestFocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    }, variant: _iphone);
  });

  group('the place of a bar:', () {
    const around = Around(keyboard: 300);
    late FocusNode node;
    setUp(() => node = FocusNode());
    tearDown(() => node.dispose());

    Widget field({Key? key}) => KeyboardBar(
      key: key,
      focusNode: node,
      onDone: node.unfocus,
      child: Focus(
        focusNode: node,
        child: const SizedBox(key: Key('field'), width: 100, height: 40),
      ),
    );

    testWidgets('the space follows a new text size while the bar shows', (tester) async {
      // The same widget each time: only the text size is new.
      final page = field();
      for (final (textSize, isHigher) in [(1.0, false), (3.0, true), (1.0, false)]) {
        await tester.pumpMono(page, around: around.copyWith(textSize: textSize));
        node.requestFocus();
        await tester.pumpAndSettle();
        expect(tester.bar!.height > 44, isHigher);
        expect(tester.insetsAt(find.byKey(const Key('field'))), 300 + tester.bar!.height, reason: '$textSize');
      }
    }, variant: _iphone);

    testWidgets('in a page that ends above the keyboard, as the body of a Scaffold does', (tester) async {
      await tester.pumpMono(
        Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: MediaQuery.removeViewInsets(
              context: context,
              removeBottom: true,
              child: Align(alignment: Alignment.bottomCenter, child: field()),
            ),
          ),
        ),
        alignment: null,
        around: around,
      );
      expect(tester.getRect(find.byKey(const Key('field'))).bottom, 544);
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(tester.bar!.bottom, 544);
      expect(tester.getRect(find.byKey(const Key('field'))).bottom, tester.bar!.top);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(const Key('field'))).bottom, 544);
    }, variant: _iphone);

    testWidgets('with a part of the app below the pages', (tester) async {
      await tester.pumpMono(
        Align(alignment: Alignment.bottomCenter, child: field()),
        alignment: null,
        around: around,
        builder: (context, pages) {
          final media = MediaQuery.of(context);
          return Column(
            children: [
              Expanded(
                child: MediaQuery(
                  data: media.copyWith(
                    size: Size(media.size.width, media.size.height - 60),
                    viewInsets: EdgeInsets.only(bottom: math.max(0, media.viewInsets.bottom - 60)),
                  ),
                  child: pages!,
                ),
              ),
              const SizedBox(height: 60),
            ],
          );
        },
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(tester.bar!.bottom, 544, reason: 'Directly above the keyboard, and not 60 px higher');
      expect(tester.insetsAt(find.byKey(const Key('field'))), 240 + tester.bar!.height);
    }, variant: _iphone);

    testWidgets('in an app in an app, the bar counts one time in the two apps', (tester) async {
      await tester.pumpMono(
        Builder(
          builder: (context) => Column(
            children: [
              SizedBox(key: const Key('outer'), height: MediaQuery.viewInsetsOf(context).bottom),
              Expanded(
                child: MonoApp(home: Center(child: field())),
              ),
            ],
          ),
        ),
        alignment: null,
        around: around,
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(tester.bar!.bottom, 544);
      final insets = 300 + tester.bar!.height;
      expect(tester.insetsAt(find.byKey(const Key('field'))), insets);
      expect(tester.getSize(find.byKey(const Key('outer'))).height, insets);
    }, variant: _iphone);

    testWidgets('with no MonoRoot, the bar is above the actions at the bottom edge, and the field knows it', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Windows.phone
        ..viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.reset);
      late double inField;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          pageRouteBuilder: <T>(settings, builder) =>
              PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
          home: BottomEdge(
            barsAboveKeyboard: 60,
            child: Center(
              child: KeyboardBar(
                focusNode: node,
                onDone: node.unfocus,
                child: Focus(
                  focusNode: node,
                  child: Builder(
                    builder: (context) {
                      inField = BottomEdge.of(context);
                      return const SizedBox(key: Key('field'), width: 100, height: 40);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(inField, 360);
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(tester.bar!.bottom, 844 - 360);
      expect(inField, 360 + tester.bar!.height);
      expect(tester.insetsAt(find.byKey(const Key('field'))), 300);
      node.unfocus();
      await tester.pumpAndSettle();
      expect((tester.bar, inField), (null, 360));
    }, variant: _iphone);

    // The context of `builder` is above the MonoRoot, thus these insets have only the keyboard.
    Future<void> pumpLimited(WidgetTester tester, Widget page, Around around) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = around.size;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, pages) => MonoRoot(
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
              child: pages!,
            ),
          ),
          home: page,
        ),
      );
    }

    testWidgets('in an app that limits the text size around its pages, a number', (tester) async {
      await pumpLimited(
        tester,
        const MonoPageBody(
          child: MonoTextField(label: 'Price', type: MonoTextFieldType.amount),
        ),
        around,
      );
      await tester.showKeyboard(find.byType(EditableText));
      tester.openKeyboard(300);
      await tester.pumpAndSettle();
      expect(tester.bar!.bottom, 844 - 300);
    }, variant: _iphone);

    testWidgets('in an app that limits the text size around its pages, the toolbar of the text editor', (tester) async {
      const window = Around(size: Windows.tablet);
      await pumpLimited(
        tester,
        const MonoPageBody(
          child: MonoRichTextEditor(label: 'Text', initialValue: 'one'),
        ),
        window,
      );
      await tester.tapAt(tester.getCenter(find.byType(MonoRichTextEditor)));
      await tester.pumpAndSettle();
      tester.openKeyboard(336);
      await tester.pumpAndSettle();
      expect(tester.bar!.bottom, window.size.height - 336);
    }, variant: _phones);
  });
}

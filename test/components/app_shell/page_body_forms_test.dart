// The bars of these packages cover a page.
// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart' show CupertinoTabBar, CupertinoTabScaffold;
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show MaterialApp, Scaffold;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/common_tests.dart';

/// The parts of a page that the app can give and take away.
typedef _Form = ({bool bar, bool head, bool actions, double? maxWidth, bool scrolls, double width});

const _start = (bar: false, head: false, actions: false, maxWidth: null, scrolls: true, width: 390.0);

/// Each step changes one parameter. Together they go through each pair of the parts, in a narrow and in a wide window.
const List<(String, _Form)> _steps = [
  ('the action bar comes', (bar: false, head: false, actions: true, maxWidth: null, scrolls: true, width: 390)),
  ('the head comes', (bar: false, head: true, actions: true, maxWidth: null, scrolls: true, width: 390)),
  ('the app bar comes', (bar: true, head: true, actions: true, maxWidth: null, scrolls: true, width: 390)),
  ('the window becomes wide', (bar: true, head: true, actions: true, maxWidth: null, scrolls: true, width: 1280)),
  ('the column becomes narrow', (bar: true, head: true, actions: true, maxWidth: 560, scrolls: true, width: 1280)),
  ('the action bar goes', (bar: true, head: true, actions: false, maxWidth: 560, scrolls: true, width: 1280)),
  ('the head goes', (bar: true, head: false, actions: false, maxWidth: 560, scrolls: true, width: 1280)),
  ('the action bar comes back', (bar: true, head: false, actions: true, maxWidth: 560, scrolls: true, width: 1280)),
  ('the app bar goes', (bar: false, head: false, actions: true, maxWidth: 560, scrolls: true, width: 1280)),
  ('the window becomes narrow', (bar: false, head: false, actions: true, maxWidth: 560, scrolls: true, width: 700)),
  ('the column becomes wide', (bar: false, head: false, actions: true, maxWidth: null, scrolls: true, width: 700)),
  ('all the parts go', (bar: false, head: false, actions: false, maxWidth: null, scrolls: true, width: 700)),
  ('the head comes alone', (bar: false, head: true, actions: false, maxWidth: null, scrolls: true, width: 700)),
  ('the app bar comes too', (bar: true, head: true, actions: false, maxWidth: null, scrolls: true, width: 700)),
  ('the content scrolls itself', (bar: true, head: true, actions: false, maxWidth: null, scrolls: false, width: 700)),
  ('its head goes', (bar: true, head: false, actions: false, maxWidth: null, scrolls: false, width: 700)),
  ('its window is wide', (bar: true, head: false, actions: false, maxWidth: null, scrolls: false, width: 1280)),
  ('its app bar goes', (bar: false, head: false, actions: false, maxWidth: null, scrolls: false, width: 1280)),
  ('its head comes back', (bar: false, head: true, actions: false, maxWidth: null, scrolls: false, width: 1280)),
  ('the page scrolls again', (bar: false, head: true, actions: false, maxWidth: null, scrolls: true, width: 1280)),
];

void main() {
  final entry = find.byType(EditableText);
  // The field is at a low place, thus a page that starts again is not at the place of the scroll.
  const rows = 12;
  Widget row(int index) => SizedBox(height: 60, child: Text('Line $index'));

  Widget page(_Form form, {bool hasSlivers = false}) {
    final appBar = form.bar ? const MonoAppBar.detail(title: 'Woven bag') : null;
    final head = form.head ? const MonoPageHead(title: 'Edit the product', text: 'Not saved') : null;
    final actionBar = form.actions
        ? MonoActionBar(
            primary: MonoButton(variant: MonoButtonVariant.primary, onPressed: () {}, child: const Text('Save')),
          )
        : null;
    if (hasSlivers) {
      return MonoPageBody.slivers(
        appBar: appBar,
        head: head,
        actionBar: actionBar,
        maxWidth: form.maxWidth,
        slivers: [
          SliverList.builder(itemCount: rows, itemBuilder: (context, index) => row(index)),
          const SliverToBoxAdapter(child: MonoTextField(label: 'Name')),
          SliverList.builder(itemCount: 40, itemBuilder: (context, index) => row(rows + index)),
        ],
      );
    }
    final content = Column(
      children: [
        for (var index = 0; index < rows; index++) row(index),
        const MonoTextField(label: 'Name'),
        for (var index = 0; index < 40; index++) row(rows + index),
      ],
    );
    return MonoPageBody(
      appBar: appBar,
      head: head,
      actionBar: actionBar,
      maxWidth: form.maxWidth,
      scrolls: form.scrolls,
      // With a page that does not scroll, the content is higher than its place.
      child: OverflowBox(
        fit: OverflowBoxFit.deferToChild,
        alignment: Alignment.topCenter,
        maxHeight: double.infinity,
        child: content,
      ),
    );
  }

  Around around(_Form form) =>
      Around(size: Size(form.width, 844), density: form.width < 1024 ? MonoDensity.touch : MonoDensity.pointer);

  group('app-shell/page: a field keeps its text, its cursor, and its focus', () {
    for (final hasSlivers in [false, true]) {
      testWidgets('in each change of the parts of the page, with ${hasSlivers ? 'slivers' : 'a child'}', (
        tester,
      ) async {
        Future<void> show(_Form form) =>
            tester.pumpMono(page(form, hasSlivers: hasSlivers), around: around(form), alignment: null);
        await show(_start);
        await tester.scrollUntilVisible(entry, 200, scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        await tester.showKeyboard(entry);
        await tester.enterText(entry, 'Sam');
        await tester.pumpAndSettle();
        final field = tester.state<EditableTextState>(entry);
        field.userUpdateTextEditingValue(
          field.textEditingValue.copyWith(selection: const TextSelection.collapsed(offset: 1)),
          SelectionChangedCause.keyboard,
        );
        for (final (name, form) in _steps) {
          // Slivers have no form that scrolls itself.
          if (hasSlivers && !form.scrolls) continue;
          await show(form);
          await tester.pumpAndSettle();
          final now = tester.state<EditableTextState>(entry);
          expect(now, same(field), reason: name);
          expect(now.textEditingValue.text, 'Sam', reason: name);
          expect(now.textEditingValue.selection.baseOffset, 1, reason: name);
          expect(now.widget.focusNode.hasFocus, isTrue, reason: name);
          expect(tester.testTextInput.isVisible, isTrue, reason: name);
        }
        // The text of the keyboard goes to the field.
        tester.testTextInput.enterText('Sam R');
        await tester.pumpAndSettle();
        expect(tester.state<EditableTextState>(entry).textEditingValue.text, 'Sam R');
      });
    }

    testWidgets('when the action bar comes with the first letter and goes with Save, and the page stays at its place', (
      tester,
    ) async {
      var isChanged = false;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => MonoPageBody(
            actionBar: isChanged
                ? MonoActionBar(
                    primary: MonoButton(
                      variant: MonoButtonVariant.primary,
                      onPressed: () => setState(() => isChanged = false),
                      child: const Text('Save'),
                    ),
                  )
                : null,
            child: Column(
              children: [
                MonoTextField(label: 'Name', onChanged: (value) => setState(() => isChanged = value.isNotEmpty)),
                for (var index = 0; index < 40; index++) row(index),
              ],
            ),
          ),
        ),
        alignment: null,
      );
      await tester.enterText(entry, 'S');
      await tester.pumpAndSettle();
      expect(tester.state<EditableTextState>(entry).textEditingValue.text, 'S');
      expect(tester.state<EditableTextState>(entry).widget.focusNode.hasFocus, isTrue);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();
      final place = tester.getTopLeft(find.text('Line 20'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Line 20')), place);
    });
  });

  testWidgets('app-shell/page: on a phone, a list in the page does not get the controller of the page', (tester) async {
    for (final hasActions in [false, true]) {
      await tester.pumpMono(
        MonoPageBody(
          actionBar: hasActions
              ? MonoActionBar(
                  primary: MonoButton(variant: MonoButtonVariant.primary, onPressed: () {}, child: const Text('Save')),
                )
              : null,
          child: Column(
            children: [
              ListView(shrinkWrap: true, children: [for (var index = 0; index < 30; index++) row(index)]),
            ],
          ),
        ),
        alignment: null,
      );
      final page = PrimaryScrollController.of(tester.element(find.byType(MonoPageBody)));
      expect(page.positions, hasLength(1), reason: 'with an action bar: $hasActions');
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
    'app-shell/focus-stays: Back in the bar of a page keeps the focus when the window goes over 768 px and back',
    (tester) async {
      Future<void> show(double width) => tester.pumpMono(
        page((bar: true, head: true, actions: false, maxWidth: null, scrolls: true, width: width)),
        around: Around(size: Size(width, 700), density: MonoDensity.pointer),
        alignment: null,
      );
      await show(800);
      await tester.tab();
      final back = FocusManager.instance.primaryFocus!;
      expect(back.context!.findAncestorWidgetOfExactType<MonoAppBar>(), isNotNull);
      for (final width in [700.0, 800.0, 1280.0, 390.0]) {
        await show(width);
        await tester.pumpAndSettle();
        expect(FocusManager.instance.primaryFocus, same(back), reason: '$width');
        expect(back.context!.mounted, isTrue);
      }
    },
  );

  group(
    'app-shell/content: the last line of a page shows above a bar of Material or Cupertino that covers the page:',
    () {
      const last = MonoPageBody(child: Column(children: [SizedBox(height: 1500), Text('Last line')]));
      for (final (name, home, bar) in [
        (
          'a Scaffold with extendBody',
          const Scaffold(
            extendBody: true,
            bottomNavigationBar: SizedBox(key: ValueKey('bar'), height: 90),
            body: last,
          ),
          find.byKey(const ValueKey('bar')),
        ),
        (
          'a CupertinoTabScaffold',
          CupertinoTabScaffold(
            tabBar: CupertinoTabBar(
              height: 90,
              items: const [
                BottomNavigationBarItem(icon: SizedBox(), label: 'Home'),
                BottomNavigationBarItem(icon: SizedBox(), label: 'Account'),
              ],
            ),
            tabBuilder: (context, index) => last,
          ),
          find.byType(CupertinoTabBar),
        ),
      ]) {
        testWidgets(name, (tester) async {
          tester.view
            ..devicePixelRatio = 1
            ..physicalSize = const Size(390, 844)
            ..padding = const FakeViewPadding(bottom: 34)
            ..viewPadding = const FakeViewPadding(bottom: 34);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              builder: (context, child) => MonoRoot(child: child!),
              home: home,
            ),
          );
          await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
          await tester.pumpAndSettle();
          expect(tester.getRect(find.text('Last line')).bottom, lessThanOrEqualTo(tester.getRect(bar).top));
        });
      }
    },
  );

  group('app-shell/page-head: a head above content that scrolls itself, with the on-screen keyboard:', () {
    const text = 'The product shows in the shop after you save it';
    final headText = find.text(text).hitTestable();
    Widget form({List<Widget>? actions}) => MonoPageBody(
      appBar: const MonoAppBar.detail(title: 'Product'),
      head: MonoPageHead(
        title: 'Woven bag',
        text: text,
        actions:
            actions ??
            [
              for (final name in ['Preview', 'Duplicate']) MonoButton(onPressed: () {}, child: Text(name)),
            ],
      ),
      scrolls: false,
      child: MonoForm(
        submitLabel: 'Save',
        onSubmit: (_) => null,
        children: const [MonoTextField(label: 'Name', name: 'name')],
      ),
    );

    for (final (name, around, keyboard, stays) in [
      ('a phone in landscape', const Around(size: Size(844, 390)), 200.0, false),
      ('320 px with a text of 200 %', const Around(size: Size(320, 640), textSize: 2), 260.0, false),
      ('a phone', const Around(), 336.0, true),
      ('a tablet', const Around(size: Size(834, 1194)), 400.0, true),
    ]) {
      testWidgets('$name: the user sees the field, and the head ${stays ? 'stays' : 'comes back later'}', (
        tester,
      ) async {
        await tester.pumpMono(form(), around: around, alignment: null);
        expect(headText, findsOneWidget);
        await tester.showKeyboard(entry);
        await tester.enterText(entry, 'Sam');
        await tester.pumpMono(form(), around: around.copyWith(keyboard: keyboard), alignment: null);
        await tester.pumpAndSettle();
        final field = tester.getRect(entry);
        expect(field.top, greaterThanOrEqualTo(tester.getRect(find.byType(MonoAppBar)).bottom), reason: '$field');
        expect(field.bottom, lessThanOrEqualTo(around.size.height - keyboard), reason: '$field');
        expect(headText, stays ? findsOneWidget : findsNothing);
        expect(find.semantics.byLabel('Preview'), stays ? findsOne : findsNothing);
        expect(tester.state<EditableTextState>(entry).widget.focusNode.hasFocus, isTrue);
        await tester.pumpMono(form(), around: around, alignment: null);
        await tester.pumpAndSettle();
        expect(headText, findsOneWidget);
        expect(tester.state<EditableTextState>(entry).textEditingValue.text, 'Sam');
      });
    }

    testWidgets('a field in the head keeps its focus', (tester) async {
      const around = Around(size: Size(844, 390));
      final search = [const SizedBox(width: 200, child: MonoTextField(label: 'Search'))];
      await tester.pumpMono(form(actions: search), around: around, alignment: null);
      await tester.showKeyboard(entry.first);
      await tester.pumpMono(form(actions: search), around: around.copyWith(keyboard: 200), alignment: null);
      await tester.pumpAndSettle();
      expect(entry.first.hitTestable(), findsOneWidget);
      expect(tester.state<EditableTextState>(entry.first).widget.focusNode.hasFocus, isTrue);
    });
  });

  group('app-shell/app-bar: from 768 px, the end of the bar of a page is in line with the content:', () {
    final icon = MonoIconButton(label: 'Edit', icon: const MonoIcon(MonoIcons.edit), onPressed: () {});
    final button = MonoButton(variant: MonoButtonVariant.outline, onPressed: () {}, child: const Text('Edit'));
    for (final (name, end) in [
      ('an icon button', [icon]),
      ('a widget of the app with an icon button', [Builder(builder: (context) => icon)]),
      ('a button with a text', [button]),
      ('a widget of the app with a button with a text', [icon, Builder(builder: (context) => button)]),
    ]) {
      testWidgets(name, (tester) async {
        for (final around in const [
          Around(size: Size(800, 1000)),
          Around(size: Size(1280, 800), density: MonoDensity.pointer),
          Around(size: Size(800, 1000), direction: TextDirection.rtl),
        ]) {
          await tester.pumpMono(
            MonoPageBody(
              appBar: MonoAppBar.primary(title: 'Orders', end: end),
              child: const SizedBox(key: ValueKey('content'), height: 20, width: double.infinity),
            ),
            around: around,
            alignment: null,
          );
          final shown = tester.getRect(
            end.length == 1 && !name.endsWith('text') ? find.byType(MonoIcon) : find.byType(MonoButton),
          );
          final content = tester.getRect(find.byKey(const ValueKey('content')));
          if (around.direction == TextDirection.rtl) {
            expect(shown.left, closeTo(content.left, 0.5), reason: '$around');
          } else {
            expect(shown.right, closeTo(content.right, 0.5), reason: '$around');
          }
        }
      });
    }
  });

  for (final (name, bar) in <(String, MonoAppBar Function(List<Widget> end))>[
    ('primary', (end) => MonoAppBar.primary(title: 'Orders', end: end)),
    ('detail', (end) => MonoAppBar.detail(title: 'Orders', backTo: 'Sales', onBack: () {}, end: end)),
  ]) {
    testWidgets('app-shell/focus-stays: a field in the $name bar of a page keeps its text and its focus', (
      tester,
    ) async {
      const search = SizedBox(width: 180, child: _BarField());
      final edit = MonoIconButton(label: 'Edit', icon: const MonoIcon(MonoIcons.edit), onPressed: () {});
      Future<void> show(double width, List<Widget> end) => tester.pumpMono(
        MonoPageBody(appBar: bar(end), child: const Text('Content')),
        around: Around(size: Size(width, 900)),
        alignment: null,
      );
      await show(800, const [search]);
      await tester.showKeyboard(entry);
      await tester.enterText(entry, 'Sam');
      final before = tester.state<EditableTextState>(entry);
      for (final (width, end) in <(double, List<Widget>)>[
        (767, const [search]),
        (768, const [search]),
        (1280, const [search]),
        (1280, [search, edit]),
        (600, [search, edit]),
        (600, const [search]),
        (800, const [search]),
      ]) {
        await show(width, end);
        await tester.pumpAndSettle();
        final reason = '$width, ${end.length} actions';
        expect(tester.state<EditableTextState>(entry), same(before), reason: reason);
        expect(before.textEditingValue.text, 'Sam', reason: reason);
        expect(before.widget.focusNode.hasFocus, isTrue, reason: reason);
      }
    });
  }
}

/// A field of the app for the app bar, with its own state.
class _BarField extends StatefulWidget {
  const _BarField();

  @override
  State<_BarField> createState() => _BarFieldState();
}

class _BarFieldState extends State<_BarField> {
  final _text = TextEditingController();
  final _node = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EditableText(
    controller: _text,
    focusNode: _node,
    style: DefaultTextStyle.of(context).style,
    cursorColor: context.mono.color.fg,
    backgroundCursorColor: context.mono.color.fg,
  );
}

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/bottom_edge.dart';
import 'package:monorithm_ui/src/base/written_text.dart';
import 'package:monorithm_ui/src/components/action_bar/action_bar.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/rich_text_editor.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/components/toast/toast.dart';
import 'package:monorithm_ui/src/components/toast/toast_item.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a action-bar/forced-colors: Flutter has no forced colors.
// n/a action-bar/tv: this package has no TV.
// n/a action-bar/car: this package has no car display.
// n/a action-bar/watch: this package has no watch.
// n/a action-bar/xr: this package has no headset.

const _wide = Around(size: Size(1024, 768));
const _long = 'Save the changes and send the report to each member of the group';

void main() {
  Finder button(String label) => find.widgetWithText(MonoButton, label);
  Rect box(WidgetTester tester, String label) => tester.getRect(button(label));
  Rect look(WidgetTester tester, String label) =>
      tester.getRect(find.descendant(of: button(label), matching: find.byType(DecoratedBox)).first);
  Rect bar(WidgetTester tester) => tester.getRect(find.byType(MonoActionBar));

  MonoButton action(String label, {VoidCallback? onPressed, MonoButtonVariant variant = MonoButtonVariant.secondary}) =>
      MonoButton(variant: variant, onPressed: onPressed ?? () {}, child: Text(label));
  MonoActionBar actions({
    MonoActionBarLayout layout = MonoActionBarLayout.auto,
    String save = 'Save',
    String? status,
    Widget? startAction,
    String? label,
    VoidCallback? onSave,
  }) => MonoActionBar(
    layout: layout,
    label: label,
    status: status,
    startAction: startAction,
    secondary: [action('Help'), action('Cancel')],
    primary: action(save, variant: MonoButtonVariant.primary, onPressed: onSave),
  );

  testWidgets('action-bar/row action-bar/direction: a row at the end side with the primary action last', (
    tester,
  ) async {
    await tester.pumpMono(actions(), around: _wide);
    expect(box(tester, 'Save').right, bar(tester).right);
    expect(look(tester, 'Save').left - look(tester, 'Cancel').right, 8);
    expect(look(tester, 'Cancel').left - look(tester, 'Help').right, 8);
    expect(look(tester, 'Save').center.dy, look(tester, 'Help').center.dy);
    await tester.pumpMono(
      actions(),
      around: const Around(size: Size(1024, 768), direction: TextDirection.rtl),
    );
    expect(box(tester, 'Save').left, bar(tester).left);
    expect(box(tester, 'Cancel').left, greaterThan(box(tester, 'Save').right));
  });

  for (final (density, height) in [(MonoDensity.touch, 52.0), (MonoDensity.pointer, 40.0)]) {
    testWidgets('action-bar/stack action-bar/density: a column with the primary action first, ${density.name}', (
      tester,
    ) async {
      await tester.pumpMono(actions(), around: Around(density: density));
      final order = ['Save', 'Cancel', 'Help'];
      for (final (index, label) in order.indexed) {
        expect((look(tester, label).width, look(tester, label).height), (390, height));
        if (index > 0) expect(look(tester, label).top - look(tester, order[index - 1]).bottom, 12);
      }
    });
  }

  testWidgets('action-bar/stack: a phone in landscape has a column', (tester) async {
    await tester.pumpMono(actions(), around: const Around(size: Windows.landscape));
    expect(box(tester, 'Save').bottom, lessThan(box(tester, 'Cancel').top));
  });

  testWidgets('action-bar/container: a panel selects the layout for all widths', (tester) async {
    await tester.pumpMono(actions(layout: MonoActionBarLayout.stack), around: _wide);
    expect(box(tester, 'Save').bottom, lessThan(box(tester, 'Cancel').top));
    await tester.pumpMono(actions(layout: MonoActionBarLayout.row));
    expect(box(tester, 'Save').center.dy, box(tester, 'Cancel').center.dy);
  });

  testWidgets('action-bar/order: the focus and a screen reader have the same order in the two layouts', (tester) async {
    for (final layout in [MonoActionBarLayout.row, MonoActionBarLayout.stack]) {
      await tester.pumpMono(
        Column(
          children: [
            actions(layout: layout, status: 'Saved', startAction: action('Undo')),
            actions(layout: layout, save: 'Send'),
          ],
        ),
      );
      const order = ['Undo', 'Help', 'Cancel', 'Save', 'Help', 'Cancel', 'Send'];
      expect(tester.spoken(), ['Saved', ...order]);
      primaryFocus?.unfocus();
      for (final label in order) {
        await tester.tab();
        expect(
          find.descendant(of: find.byElementPredicate((it) => it == primaryFocus!.context), matching: find.text(label)),
          findsOneWidget,
        );
      }
    }
  });

  testWidgets('action-bar/order: an action keeps the focus when the layout changes', (tester) async {
    await tester.pumpMono(actions(layout: MonoActionBarLayout.row));
    await tester.tab(times: 2);
    final focused = primaryFocus;
    await tester.pumpMono(actions(layout: MonoActionBarLayout.stack));
    expect(primaryFocus, focused);
    expect(focused!.context!.mounted, isTrue);
  });

  testWidgets('action-bar/one-primary: a second primary action is an error', (tester) async {
    await tester.pumpMono(
      MonoActionBar(
        primary: action('Save', variant: MonoButtonVariant.primary),
        secondary: [action('Send', variant: MonoButtonVariant.primary)],
      ),
    );
    expect(tester.takeException(), isAssertionError);
  });

  group('action-bar/start:', () {
    testWidgets('at the start side of the row, and last in the column', (tester) async {
      await tester.pumpMono(actions(status: 'Saved 2 minutes ago'), around: _wide);
      expect(tester.getRect(find.text('Saved 2 minutes ago')).left, bar(tester).left);
      expect(box(tester, 'Save').right, bar(tester).right);
      await tester.pumpMono(actions(startAction: action('Delete')));
      expect(look(tester, 'Delete').top - look(tester, 'Help').bottom, 12);
      expect(look(tester, 'Delete').width, 390, reason: 'An action that is alone has the full width');
    });

    testWidgets('an action next to a text keeps its size, and goes below a long text', (tester) async {
      await tester.pumpMono(actions(status: 'Saved', startAction: action('Undo')));
      expect(look(tester, 'Undo').width, lessThan(120));
      expect(look(tester, 'Undo').height, 44);
      expect(look(tester, 'Undo').left - tester.getRect(find.text('Saved')).right, 8);
      await tester.pumpMono(
        actions(status: 'Saved 2 minutes ago by Sam Rivera', startAction: action('Undo')),
        around: const Around(size: Windows.narrow, textSize: 2),
      );
      expect(look(tester, 'Undo').top, greaterThan(tester.getRect(find.textContaining('Saved')).bottom));
      expect(look(tester, 'Undo').width, lessThan(200));
    });
  });

  testWidgets('action-bar/wrap: the actions go to a second row, and a long label goes to a second line', (
    tester,
  ) async {
    await tester.pumpMono(
      SizedBox(
        width: 288,
        child: actions(layout: MonoActionBarLayout.row, save: _long, status: 'Saved'),
      ),
    );
    final area = bar(tester);
    expect(box(tester, _long).top, greaterThanOrEqualTo(box(tester, 'Cancel').bottom));
    for (final label in ['Help', 'Cancel', _long]) {
      expect(box(tester, label).left, greaterThanOrEqualTo(area.left - 0.01));
      expect(box(tester, label).right, lessThanOrEqualTo(area.right + 0.01));
    }
    final label = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(_long), matching: find.byType(RichText)),
    );
    expect(label.didExceedMaxLines, isFalse);
    expect(label.size.height, greaterThan(40));
  });

  testWidgets('action-bar/role: only a bar with a name is a group', (tester) async {
    await tester.pumpMono(actions(label: 'Actions of the order'));
    expect(tester.semanticsOf(find.byType(MonoActionBar)).label, 'Actions of the order');
    await tester.pumpMono(actions());
    expect(tester.spoken(), ['Help', 'Cancel', 'Save']);
  });

  fingerAndMouse('action-bar/no-moment: only the action emits its moment', (tester, press) async {
    final moments = await tester.pumpMono(actions());
    await press(button('Save'));
    expect(moments, [moment(MonoMoment.press, 'button')]);
  });

  group('at the bottom edge,', () {
    Widget page({bool flush = false, Widget? child, String save = 'Save', VoidCallback? onSave}) => MonoActionBarView(
      flush: flush,
      bar: actions(layout: MonoActionBarLayout.row, save: save, onSave: onSave),
      child: child ?? const SizedBox(height: 2000, child: Text('Content')),
    );
    Rect fill(WidgetTester tester) =>
        tester.getRect(find.ancestor(of: find.byType(MonoActionBar), matching: find.byType(CustomPaint)).first);
    double top(WidgetTester tester) => fill(tester).top;

    testWidgets('action-bar/bottom: it stays while the content scrolls, with its fill, its line, and its padding', (
      tester,
    ) async {
      await tester.pumpMono(page(), alignment: null);
      final before = fill(tester);
      expect((before.left, before.right, before.bottom), (0, 390, 844));
      expect(bar(tester), const Rect.fromLTRB(16, 844 - 16 - 44, 374, 844 - 16));
      expect(before.height, 44 + 32 + 1);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(fill(tester), before);
      final color = tester.monoAt(find.byType(MonoActionBar)).color;
      expect(
        tester.renderObject(find.ancestor(of: find.byType(MonoActionBar), matching: find.byType(CustomPaint)).first),
        paints
          ..rect(rect: Offset.zero & before.size, color: color.surface)
          ..rect(rect: const Rect.fromLTWH(0, 0, 390, 1), color: color.lineSubtle),
      );
    });

    group('action-bar/bottom: a toast is 16 px above the bar:', () {
      Finder surface() => find.descendant(
        of: find.byType(ToastItem),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).boxShadow != null,
        ),
      );
      Future<void> frames(WidgetTester tester) async {
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
      }

      Future<void> show(WidgetTester tester) async {
        MonoToasts.of(tester.element(find.byType(MonoActionBarView).last))
            .show(tone: MonoToastTone.success, title: 'Saved');
        await frames(tester);
      }

      double bottomOf(WidgetTester tester) => tester.getRect(surface().first).bottom;

      testWidgets('with a safe area, and with an open keyboard', (tester) async {
        const phone = Around(padding: EdgeInsets.only(bottom: 34));
        await tester.pumpMono(page(), alignment: null, around: phone);
        await show(tester);
        expect(top(tester), 844 - 34 - 77);
        expect(bottomOf(tester), top(tester) - 16);
        await tester.pumpMono(page(), alignment: null, around: phone.copyWith(keyboard: 300), settle: false);
        await frames(tester);
        expect(top(tester), 844 - 300 - 77);
        expect(bottomOf(tester), top(tester) - 16);
        await tester.pump(const Duration(seconds: 6));
      });

      testWidgets('the bar goes away while the toast shows', (tester) async {
        await tester.pumpMono(KeyedSubtree(child: page()), alignment: null);
        await show(tester);
        expect(bottomOf(tester), top(tester) - 16);
        await tester.pumpMono(const KeyedSubtree(child: SizedBox()), alignment: null, settle: false);
        await frames(tester);
        expect(bottomOf(tester), 844 - 16);
        await tester.pump(const Duration(seconds: 6));
      });

      testWidgets('only the page that shows counts', (tester) async {
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpMono(page(), alignment: null, navigatorKey: navigator);
        await show(tester);
        final first = top(tester);
        expect(bottomOf(tester), first - 16);
        navigator.currentState!.push(
          PageRouteBuilder<void>(pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xff000000))),
        );
        await frames(tester);
        expect(bottomOf(tester), 844 - 16);
        navigator.currentState!.pop();
        await frames(tester);
        expect(bottomOf(tester), first - 16);
        await tester.pump(const Duration(seconds: 6));
      });

      testWidgets('a bar in the middle of the window, and a low window, take no space', (tester) async {
        await tester.pumpMono(Center(child: SizedBox(height: 300, child: page())), alignment: null);
        await show(tester);
        expect(bottomOf(tester), 844 - 16);
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpMono(page(), alignment: null, around: const Around(size: Size(844, 319)));
        await show(tester);
        expect(bottomOf(tester), 319 - 16);
        await tester.pump(const Duration(seconds: 6));
      });
    });

    testWidgets('action-bar/bottom: with less than 320 px, it is at the end of the content', (tester) async {
      await tester.pumpMono(page(), alignment: null, around: const Around(size: Size(844, 319)));
      expect(find.byType(MonoActionBar), findsNothing);
      await tester.pumpMono(page(), alignment: null, around: const Around(size: Size(844, 320)));
      expect(fill(tester).bottom, 320);
      // A phone in landscape with an open keyboard. The bar keeps its state.
      await tester.pumpMono(
        page(child: const SizedBox(height: 100)),
        alignment: null,
        around: const Around(size: Windows.landscape),
      );
      await tester.tab();
      final focused = primaryFocus;
      await tester.pumpMono(
        page(child: const SizedBox(height: 100)),
        alignment: null,
        around: const Around(size: Windows.landscape, keyboard: 200),
      );
      expect(top(tester), 100);
      expect(primaryFocus, focused);
    });

    testWidgets('action-bar/flush: in a wide page, the fill and the line have the full width', (tester) async {
      final view = find.byType(MonoActionBarView);
      RenderObject paint() =>
          tester.renderObject(find.ancestor(of: find.byType(MonoActionBar), matching: find.byType(CustomPaint)).first);
      const around = Around(size: Windows.landscape);
      MonoActionBarView narrow(double? maxWidth) => MonoActionBarView(
        flush: true,
        maxWidth: maxWidth,
        bar: MonoActionBar(
          primary: MonoButton(onPressed: () {}, child: const Text('Save')),
        ),
        child: const SizedBox(key: ValueKey('content'), height: 900, width: double.infinity),
      );
      const margin = EdgeInsets.symmetric(horizontal: 24);
      await tester.pumpMono(
        Padding(padding: margin, child: narrow(560)),
        around: around,
        alignment: null,
      );
      expect(tester.getRect(find.byKey(const ValueKey('content'))).width, 560);
      expect(tester.getRect(find.byType(MonoActionBar)).width, 560);
      final color = tester.monoAt(view).color;
      final height = fill(tester).height;
      expect(paint(), paints..rect(rect: Rect.fromLTRB(-24, 0, 820, height), color: color.surface));
      await tester.pumpMono(
        Center(child: SizedBox(width: 560, child: narrow(null))),
        around: around,
        alignment: null,
      );
      expect(
        paint(),
        paints
          ..rect(rect: Rect.fromLTRB(-142, 0, 702, height), color: color.surface)
          ..rect(rect: const Rect.fromLTRB(-142, 0, 702, 1), color: color.lineSubtle),
        reason: 'A column in the middle',
      );
      await tester.pumpMono(
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: margin,
            child: SizedBox(width: 400, child: narrow(null)),
          ),
        ),
        around: around,
        alignment: null,
      );
      expect(
        paint(),
        paints..rect(rect: Rect.fromLTRB(-24, 0, 424, height)),
        reason: 'A column with a different one next to it',
      );
    });

    testWidgets('action-bar/flush: the actions align with the content, and the fill goes over the margin', (
      tester,
    ) async {
      await tester.pumpMono(
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: page(flush: true)),
        alignment: null,
      );
      expect((bar(tester).left, bar(tester).right), (16, 374));
      expect(tester.getTopLeft(find.text('Content')).dx, 16);
      expect(
        tester.renderObject(find.ancestor(of: find.byType(MonoActionBar), matching: find.byType(CustomPaint)).first),
        paints..rect(rect: Rect.fromLTRB(-16, 0, 374, fill(tester).height)),
      );
    });

    testWidgets('action-bar/keyboard-inset: above the safe area, and above the keyboard in place of it', (
      tester,
    ) async {
      const safe = EdgeInsets.only(bottom: 34);
      await tester.pumpMono(page(), alignment: null, around: const Around(padding: safe));
      expect((bar(tester).bottom, fill(tester).bottom), (844 - 34 - 16, 844));
      await tester.pumpMono(page(), alignment: null, around: const Around(padding: safe, keyboard: 300));
      expect(bar(tester).bottom, 844 - 300 - 16);
    });

    testWidgets('action-bar/focus-hidden: the line of a rich text editor stays above the bar', (tester) async {
      final text = [for (var i = 1; i <= 40; i++) 'Line $i'].join('\n\n');
      final view = page(
        child: Padding(
          padding: const EdgeInsets.only(top: 200, bottom: 400),
          child: MonoRichTextEditor(label: 'Text', initialValue: text),
        ),
      );
      await tester.pumpMono(view, alignment: null, around: _wide);
      Rect caret() {
        final text = WrittenText.focused!;
        return MatrixUtils.transformRect(text.box!.getTransformTo(null), text.lineOfCaret!);
      }

      final editor = find.byType(MonoRichTextEditor);
      await tester.tapAt(tester.getTopLeft(editor) + const Offset(60, 160));
      await tester.pumpAndSettle();
      expect(caret().bottom, lessThanOrEqualTo(top(tester)));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(WrittenText.focused!.context.findAncestorWidgetOfExactType<MonoActionBarView>(), isNotNull);
      for (final keyboard in [0.0, 300.0]) {
        await tester.pumpMono(view, alignment: null, around: _wide.copyWith(keyboard: keyboard));
        await tester.pumpAndSettle();
        expect(caret().bottom, lessThanOrEqualTo(top(tester)), reason: '$keyboard');
        expect(caret().top, greaterThanOrEqualTo(0), reason: '$keyboard');
      }
    });

    testWidgets('action-bar/keyboard-inset: a panel counts only its covered part, and a sheet counts nothing', (
      tester,
    ) async {
      Widget panel(double below) => Padding(
        padding: EdgeInsets.only(bottom: below),
        child: page(),
      );
      await tester.pumpMono(panel(200), alignment: null);
      expect(bar(tester).bottom, 644 - 16);
      await tester.pumpMono(panel(200), alignment: null, around: const Around(keyboard: 300));
      expect(bar(tester).bottom, 644 - 100 - 16);
      // The sheet moves up with the keyboard, and the bar does not move in it.
      for (final keyboard in [0.0, 40.0, 120.0, 300.0]) {
        await tester.pumpMono(panel(keyboard), alignment: null, around: Around(keyboard: keyboard));
        expect(bar(tester).bottom, 844 - keyboard - 16);
      }
      await tester.pumpMono(panel(280), alignment: null, around: const Around(keyboard: 280), settle: false);
      expect(bar(tester).bottom, 844 - 280 - 16, reason: 'Correct in the first frame');
    });

    testWidgets('action-bar/tab-bar: above the tab bar, also in a panel that moves with the page', (tester) async {
      const safe = EdgeInsets.only(bottom: 34);
      await tester.pumpMono(
        BottomEdge(bars: 84, child: page()),
        alignment: null,
        around: const Around(padding: safe),
      );
      expect(bar(tester).bottom, 844 - 84 - 16);
      await tester.pumpMono(
        Padding(
          padding: const EdgeInsets.only(bottom: 84),
          child: BottomEdge(bars: 84, child: page()),
        ),
        alignment: null,
        around: const Around(padding: safe),
      );
      expect(bar(tester).bottom, 844 - 84 - 16);

      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        BottomEdge(
          bars: 84,
          child: ListView(
            controller: scroll,
            children: [
              const SizedBox(height: 400),
              SizedBox(height: 400, child: page()),
              const SizedBox(height: 800),
            ],
          ),
        ),
        alignment: null,
      );
      expect(bar(tester).bottom, 844 - 84 - 16);
      scroll.jumpTo(300);
      await tester.pumpAndSettle();
      expect(bar(tester).bottom, 500 - 16);
    });

    group('action-bar/focus-hidden:', () {
      testWidgets('Tab scrolls each control above the bar', (tester) async {
        await tester.pumpMono(
          page(child: Column(children: [for (var i = 0; i < 40; i++) action('Item $i')])),
          alignment: null,
        );
        for (var i = 0; i < 25; i++) {
          await tester.tab();
          await tester.pumpAndSettle();
          expect(box(tester, 'Item $i').bottom, lessThanOrEqualTo(top(tester)));
        }
      });

      testWidgets('a control stays above the bar when the bar or the keyboard becomes higher', (tester) async {
        final around = [
          (page: page, around: const Around()),
          (page: ({Widget? child}) => page(child: child, save: '$_long $_long'), around: const Around()),
          (page: page, around: const Around(keyboard: 300)),
        ];
        final items = Column(children: [for (var i = 0; i < 40; i++) action('Item $i')]);
        final last = ((844 - 77) / 44).floor() - 1;
        await tester.pumpMono(page(child: items), alignment: null);
        await tester.tab(times: last + 1);
        await tester.pumpAndSettle();
        for (final step in around) {
          await tester.pumpMono(step.page(child: items), alignment: null, around: step.around);
          expect(box(tester, 'Item $last').bottom, lessThanOrEqualTo(top(tester)));
        }
      });

      testWidgets('the scroll waits for the end of a press', (tester) async {
        final presses = <int>[];
        final items = Column(
          children: [for (var i = 0; i < 40; i++) action('Item $i', onPressed: () => presses.add(i))],
        );
        await tester.pumpMono(page(child: items), alignment: null);
        final last = ((844 - 77) / 44).floor();
        expect(box(tester, 'Item $last').bottom, greaterThan(top(tester)));
        final place = box(tester, 'Item $last').topCenter + const Offset(0, 6);
        final mouse = await tester.startGesture(place, kind: PointerDeviceKind.mouse);
        await tester.pump(const Duration(milliseconds: 400));
        expect(box(tester, 'Item $last').topCenter + const Offset(0, 6), place);
        await mouse.up();
        await tester.pumpAndSettle();
        expect(presses, [last]);
        expect(box(tester, 'Item $last').bottom, lessThanOrEqualTo(top(tester)));
      });

      testWidgets('the line that the user writes stays above the bar', (tester) async {
        final text = TextEditingController();
        addTearDown(text.dispose);
        Widget fields() => page(
          child: Column(
            children: [
              const SizedBox(height: 300),
              MonoTextField.multiline(label: 'Note', controller: text, maxLines: null),
              const SizedBox(height: 300),
            ],
          ),
        );
        double caret() {
          final entry = tester.state<EditableTextState>(find.byType(EditableText)).renderEditable;
          return entry.localToGlobal(entry.getLocalRectForCaret(text.selection.extent).bottomLeft).dy;
        }

        await tester.pumpMono(fields(), alignment: null);
        await tester.tap(find.byType(EditableText));
        await tester.pumpMono(fields(), alignment: null, around: const Around(keyboard: 200));
        await tester.enterText(find.byType(EditableText), List.filled(30, 'line').join('\n'));
        await tester.pumpAndSettle();
        expect(caret(), lessThanOrEqualTo(top(tester)));
        await tester.pumpMono(fields(), alignment: null, around: const Around(keyboard: 330));
        expect(caret(), lessThanOrEqualTo(top(tester)));
      });

      testWidgets('a short page scrolls its last field above the bar', (tester) async {
        Widget fields() => page(
          child: const Column(
            children: [
              SizedBox(height: 600),
              MonoTextField(label: 'Code', help: 'The code is on the parcel'),
            ],
          ),
        );
        await tester.pumpMono(fields(), alignment: null);
        await tester.tap(find.byType(EditableText));
        await tester.pumpMono(fields(), alignment: null, around: const Around(keyboard: 300));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.text('The code is on the parcel')).bottom, lessThanOrEqualTo(top(tester)));
      });
    });
  });

  final samples = <String, WidgetBuilder>{
    'actions': (_) => actions(status: 'Saved 2 minutes ago', startAction: action('Undo')),
    'a long label': (_) => actions(save: _long, startAction: action('Delete')),
  };
  sizeTests('action-bar', samples);
  targetTests('action-bar', samples);
  contrastTests('action-bar', samples);
}

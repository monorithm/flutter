import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/action_space.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

void main() {
  Finder button() => find.byType(MonoButton);

  /// The box with the fill and the border, without the target around it.
  Finder box() => find.descendant(of: button(), matching: find.byType(FocusRing));
  BoxDecoration look(WidgetTester tester) =>
      tester.widget<DecoratedBox>(find.descendant(of: button(), matching: find.byType(DecoratedBox)).first).decoration
          as BoxDecoration;
  TextStyle labelStyle(WidgetTester tester, String label) =>
      tester.renderObject<RenderParagraph>(find.text(label)).text.style!;

  testWidgets('button/role button/name: a screen reader gets a button with the label', (tester) async {
    await tester.pumpMono(MonoButton(onPressed: () {}, child: const Text('Save')));
    expect(
      tester.getSemantics(button()),
      isSemantics(label: 'Save', isButton: true, isEnabled: true, hasTapAction: true, isFocusable: true),
    );
  });

  fingerAndMouse('button/moment: a press emits the moment press at the release', (tester, press) async {
    var presses = 0;
    final moments = await tester.pumpMono(MonoButton(onPressed: () => presses++, child: const Text('Save')));
    await press(button());
    expect(presses, 1);
    expect(moments, [moment(MonoMoment.press, 'button')]);
  });

  testWidgets('button/keyboard: Tab goes to the button, and Enter and Space press it', (tester) async {
    var presses = 0;
    await tester.pumpMono(MonoButton(onPressed: () => presses++, child: const Text('Save')));
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(presses, 2);
  });

  testWidgets('button/size button/target: the density and the size give the height and the target', (tester) async {
    const heights = {
      (MonoDensity.pointer, MonoButtonSize.sm): 28.0,
      (MonoDensity.pointer, MonoButtonSize.md): 32.0,
      (MonoDensity.pointer, MonoButtonSize.lg): 40.0,
      (MonoDensity.touch, MonoButtonSize.sm): 36.0,
      (MonoDensity.touch, MonoButtonSize.md): 44.0,
      (MonoDensity.touch, MonoButtonSize.lg): 52.0,
    };
    for (final MapEntry(key: (density, size), value: height) in heights.entries) {
      await tester.pumpMono(
        MonoButton(size: size, onPressed: () {}, child: const Text('Save')),
        around: Around(density: density),
      );
      expect(tester.getSize(box()).height, height);
      final target = density == MonoDensity.touch ? 44.0 : 24.0;
      expect(tester.getSize(button()).height, height < target ? target : height);
    }
  });

  testWidgets('button/size: the height grows with the text size of the user', (tester) async {
    await tester.pumpMono(
      MonoButton(onPressed: () {}, child: const Text('Save')),
      around: const Around(textSize: 3),
    );
    final label = tester.getRect(find.text('Save'));
    final shape = tester.getRect(box());
    expect(shape.height, greaterThan(44));
    expect(shape.expandToInclude(label), shape, reason: 'The label is in the button');
  });

  testWidgets('button/wrap: a long label goes to a second line and is never cut', (tester) async {
    const label = 'Save this product and show it';
    for (final textSize in [1.0, 2.0]) {
      await tester.pumpMono(
        SizedBox(
          width: 160,
          child: Center(
            child: MonoButton(onPressed: () {}, child: const Text(label)),
          ),
        ),
        around: Around(textSize: textSize),
      );
      final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(paragraph.size.height, greaterThan(30 * textSize));
      expect(tester.getSize(box()).width, lessThanOrEqualTo(160));
      expect(tester.getSize(box()).height, greaterThanOrEqualTo(paragraph.size.height));
    }
  });

  testWidgets('button/wrap: two lines have the padding and the border above and below them', (tester) async {
    await tester.pumpMono(
      SizedBox(
        width: 160,
        child: Center(
          child: MonoButton(onPressed: () {}, child: const Text('Save this product and show it')),
        ),
      ),
    );
    // Two lines of 22 px, the padding of 2 px, and the border of 1 px.
    expect(tester.getSize(box()).height, 50);
  });

  testWidgets('button/block: the button takes the full width and keeps its height', (tester) async {
    await tester.pumpMono(MonoButton(block: true, onPressed: () {}, child: const Text('Save')));
    expect(tester.getSize(box()), const Size(390, 44));
  });

  testWidgets('button/variant: the variant sets the fill, the border, and the label', (tester) async {
    for (final brightness in Brightness.values) {
      final mono = MonoTokens(brightness: brightness);
      final color = mono.color;
      final expected = {
        MonoButtonVariant.primary: (color.primary, null, color.primaryFg, mono.fontWeight.strong),
        MonoButtonVariant.secondary: (color.selected, color.line, color.fg, mono.fontWeight.regular),
        MonoButtonVariant.outline: (null, color.line, color.fg, mono.fontWeight.regular),
        MonoButtonVariant.ghost: (null, null, color.fg, mono.fontWeight.regular),
        MonoButtonVariant.destructive: (color.dangerSoft, null, color.dangerText, mono.fontWeight.strong),
        MonoButtonVariant.link: (null, null, color.accentText, mono.fontWeight.regular),
      };
      for (final MapEntry(key: variant, value: (fill, border, label, weight)) in expected.entries) {
        await tester.pumpMono(
          MonoButton(variant: variant, onPressed: () {}, child: const Text('Save')),
          around: Around(brightness: brightness),
        );
        Color? visible(Color? value) => value == null || value.a == 0 ? null : value;
        expect(visible(look(tester).color), fill, reason: '$variant');
        expect(visible((look(tester).border! as Border).top.color), border, reason: '$variant');
        expect(labelStyle(tester, 'Save').color, label, reason: '$variant');
        expect(labelStyle(tester, 'Save').fontWeight, weight, reason: '$variant');
      }
    }
  });

  testWidgets('button/hover: only a mouse shows the hover state', (tester) async {
    await tester.pumpMono(MonoButton(onPressed: () {}, child: const Text('Save')));
    final color = tester.monoAt(button()).color;
    await tester.hover(button());
    await tester.pumpAndSettle();
    expect(look(tester).color, color.pressed);
    expect((look(tester).border! as Border).top.color, color.lineStrong);
  });

  testWidgets('button/press: the button gets smaller in 100 ms, and a link changes its opacity', (tester) async {
    for (final variant in [MonoButtonVariant.primary, MonoButtonVariant.link]) {
      await tester.pumpMono(MonoButton(variant: variant, onPressed: () {}, child: const Text('Save')));
      final width = tester.getRect(box()).width;
      final finger = await tester.startGesture(tester.getCenter(button()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final isLink = variant == MonoButtonVariant.link;
      expect(tester.getRect(box()).width, closeTo(isLink ? width : width * 0.97, 0.01));
      await tester.pumpAndSettle();
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, isLink ? 0.8 : 1);
      await finger.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('button/focus: the ring shows for the keyboard and not for a press', (tester) async {
    await tester.pumpMono(MonoButton(onPressed: () {}, child: const Text('Save')));
    bool ring() => tester.widget<FocusRing>(box()).show;
    await tester.click(button());
    await tester.pumpAndSettle();
    expect(ring(), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(ring(), isTrue);
  });

  testWidgets('button/disabled: it has the opacity and the cause, keeps the focus, and does nothing', (tester) async {
    final moments = await tester.pumpMono(
      const MonoButton(onPressed: null, disabledReason: 'Add a photo first', child: Text('Publish')),
    );
    expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, tester.monoAt(button()).opacity.disabled);
    await tester.tab();
    expect(
      tester.getSemantics(button()),
      isSemantics(label: 'Publish', hint: 'Add a photo first', isButton: true, isEnabled: false, isFocused: true),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tap(button());
    expect(moments, isEmpty);
  });

  testWidgets('button/loading: the label changes, and the look, the width, and the focus stay', (tester) async {
    var presses = 0;
    Widget save({required bool loading}) => MonoButton(
      variant: MonoButtonVariant.primary,
      loading: loading,
      loadingLabel: 'Saving the product',
      onPressed: () => presses++,
      child: const Text('Save'),
    );
    final moments = await tester.pumpMono(save(loading: false));
    final size = tester.getSize(box());
    await tester.tab();
    await tester.pumpMono(save(loading: true), moments: moments, settle: false);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getSize(box()), size);
    expect(find.byType(Spinner), findsWidgets);
    expect(look(tester).color, tester.monoAt(button()).color.primary);
    expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 1);
    expect(
      tester.getSemantics(button()),
      isSemantics(label: 'Saving the product', isButton: true, isEnabled: true, isFocused: true),
    );
    expect(tester.semanticsOf(button()).value, isNotEmpty, reason: 'The state busy, in words');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tap(button());
    expect(presses, 0);
    expect(moments, isEmpty);
  });

  testWidgets('button/loading: a loading button with no action keeps its look', (tester) async {
    await tester.pumpMono(
      const MonoButton(
        loading: true,
        loadingLabel: 'Saving',
        onPressed: null,
        disabledReason: 'Wait',
        child: Text('Save'),
      ),
      settle: false,
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 1);
    expect(tester.semanticsOf(button()).hint, isEmpty);
  });

  testWidgets('button/loading: a long activity and a long label have space for two lines', (tester) async {
    for (final loading in [false, true]) {
      await tester.pumpMono(
        SizedBox(
          width: 160,
          child: Center(
            child: MonoButton(
              loading: loading,
              loadingLabel: 'Saving the changes of this product',
              onPressed: () {},
              child: const Text('Save'),
            ),
          ),
        ),
        settle: false,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getSize(box()).height, greaterThan(44), reason: 'The height does not change with the state');
    }
  });

  testWidgets('button/type: only the submit constructor sends the form', (tester) async {
    final form = _Form();
    addTearDown(form.dispose);
    var presses = 0;
    Future<void> show(Widget button) async {
      await tester.pumpMono(FormScope(registry: form, child: button));
      await tester.tap(find.byType(MonoButton));
      await tester.pumpAndSettle();
    }

    await show(MonoButton(onPressed: () => presses++, child: const Text('Add')));
    expect(presses, 1);
    expect(form.sent, isEmpty);
    await show(
      MonoButton.submit(action: 'draft', validate: false, onPressed: () => presses++, child: const Text('Save')),
    );
    expect(presses, 2);
    expect(form.sent, [('draft', false)]);
    await show(const MonoButton.submit(enabled: false, child: Text('Save')));
    expect(form.sent, hasLength(1));
  });

  test('button/link-loading: a link button has no loading state', () {
    expect(
      () => MonoButton(variant: MonoButtonVariant.link, loading: true, onPressed: () {}, child: const Text('Open')),
      throwsAssertionError,
    );
  });

  testWidgets('button/icon button/direction: the icon is at the start side, 6 px from the label', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        MonoButton(
          onPressed: () {},
          startIcon: Semantics(label: 'Plus', child: const MonoIcon(MonoIcons.plus)),
          child: const Text('Add'),
        ),
        around: Around(direction: direction),
      );
      final icon = tester.getRect(find.byType(MonoIcon));
      final label = tester.getRect(find.text('Add'));
      expect(icon.width, tester.monoAt(button()).size.icon);
      expect(direction == TextDirection.ltr ? label.left - icon.right : icon.left - label.right, 6);
      expect(tester.semanticsOf(button()).label, 'Add');
    }
  });

  testWidgets('button/motion: with reduced motion, the press has no scale and the spinner stands still', (
    tester,
  ) async {
    const around = Around(reducedMotion: true);
    await tester.pumpMono(
      MonoButton(onPressed: () {}, child: const Text('Save')),
      around: around,
    );
    await expectNoMovement(tester, box(), change: () => tester.startGesture(tester.getCenter(button())));
    await tester.pumpMono(
      MonoButton(loading: true, loadingLabel: 'Saving', onPressed: () {}, child: const Text('Save')),
      around: around,
      settle: false,
    );
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.descendant(of: find.byType(Spinner), matching: find.byType(Transform)),
      findsNothing,
      reason: 'The opacity of the spinner changes, and it does not turn',
    );
  });

  testWidgets('button/loading: with no loadingLabel, the width stays, and the activity shows only if it fits', (
    tester,
  ) async {
    for (final (label, textSize, shows) in [
      ('', 1.0, false),
      ('OK', 1.0, false),
      ('Send the order again', 1.0, true),
      ('Send the order again', 2.0, true),
    ]) {
      Widget page({required bool loading}) => MonoButton(onPressed: () {}, loading: loading, child: Text(label));
      final around = Around(textSize: textSize);
      await tester.pumpMono(page(loading: false), around: around);
      final before = tester.getSize(find.byType(MonoButton));
      await tester.pumpMono(page(loading: true), around: around, settle: false);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(MonoButton)), before);
      expect(find.text('Loading'), shows ? findsOne : findsNothing, reason: '"$label" $textSize');
      final button = tester.getRect(find.byType(MonoButton));
      expect(
        (tester.getCenter(find.byType(Spinner)).dx - button.center.dx).abs(),
        shows ? greaterThan(1) : lessThan(1),
      );
      expect(tester.getSize(find.byType(Spinner)), Size.square(tester.monoAt(find.byType(MonoButton)).size.icon));
      expect(tester.semanticsOf(find.byType(MonoButton)).label, 'Loading');
    }
    // A parent can ask for the width of the button.
    await tester.pumpMono(
      IntrinsicWidth(
        child: MonoButton(onPressed: () {}, loading: true, child: const Text('OK')),
      ),
      settle: false,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('button/loading: with the text options of the user, the activity has one line, or it does not show', (
    tester,
  ) async {
    tester.useTextOptions();
    var shows = 0;
    for (var length = 1; length <= 16; length++) {
      await tester.pumpMono(MonoButton(onPressed: () {}, loading: true, child: Text('n' * length)), settle: false);
      expect(tester.takeException(), isNull);
      if (find.text('Loading').evaluate().isEmpty) continue;
      shows++;
      final text = tester.renderObject<RenderParagraph>(find.text('Loading'));
      expect(
        text.size.width,
        greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity) - 0.01),
        reason: '$length',
      );
    }
    expect(shows, inExclusiveRange(0, 16));
  });

  testWidgets('button/type: a submit button with no form and no action tells the developer', (tester) async {
    await tester.pumpMono(const MonoButton.submit(child: Text('Save')), settle: false);
    expect('${tester.takeException()}', contains('needs a MonoForm'));
  });

  testWidgets('a parent can give its buttons a larger height, with the look in the full height', (tester) async {
    Future<double> height(double? minHeight) async {
      await tester.pumpMono(
        ActionSpace(
          minHeight: minHeight,
          child: MonoButton(onPressed: () {}, child: const Text('Save')),
        ),
      );
      return tester
          .getSize(find.descendant(of: find.byType(MonoButton), matching: find.byType(DecoratedBox)).first)
          .height;
    }

    final usual = await height(null);
    expect(await height(60), 60);
    expect(await height(10), usual);
  });

  testWidgets('button/no-direct-feedback: the button calls no service of the platform', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(MonoButton(onPressed: () {}, child: const Text('Save')));
    calls.clear();
    await tester.tap(button());
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  final samples = <String, WidgetBuilder>{
    for (final variant in MonoButtonVariant.values)
      variant.name: (_) => MonoButton(
        variant: variant,
        startIcon: const MonoIcon(MonoIcons.plus),
        onPressed: () {},
        child: const Text('Add this product to the list of the shop'),
      ),
    'loading': (_) => MonoButton(
      loading: true,
      loadingLabel: 'Saving the changes of the product',
      onPressed: () {},
      child: const Text('Save'),
    ),
    'disabled': (_) => const MonoButton(
      onPressed: null,
      disabledReason: 'Add a photo first',
      child: Text('Publish this product in the shop'),
    ),
    'large': (_) => MonoButton(
      size: MonoButtonSize.lg,
      block: true,
      endIcon: const MonoIcon(MonoIcons.chevronRight),
      onPressed: () {},
      child: const Text('Continue to the address and the payment'),
    ),
    'small': (_) => MonoButton(size: MonoButtonSize.sm, onPressed: () {}, child: const Text('Edit')),
  };
  sizeTests('button', samples);
  targetTests('button', samples);
  contrastTests('button', samples);
}

class _Form extends FormRegistry {
  final List<(String?, bool)> sent = [];

  @override
  void submit({String? action, bool validate = true}) => sent.add((action, validate));

  @override
  bool get isSending => false;

  @override
  void add(FormEntry field) {}

  @override
  void remove(FormEntry field) {}

  @override
  void changed(FormEntry field) {}

  @override
  void submitFrom(FormEntry field) {}

  @override
  String? serverErrorOf(String name) => null;
}

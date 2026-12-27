import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/cross_fade.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/tinted_area.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/name_tip.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icon_data.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

void main() {
  Finder button() => find.byType(MonoIconButton);
  Finder box() => find.descendant(of: button(), matching: find.byType(FocusRing));
  BoxDecoration look(WidgetTester tester) =>
      tester.widget<DecoratedBox>(find.descendant(of: button(), matching: find.byType(DecoratedBox)).first).decoration
          as BoxDecoration;
  Finder dot() => find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).shape == BoxShape.circle,
  );
  String tip(WidgetTester tester) => tester.widget<NameTip>(find.byType(NameTip)).text;

  MonoIconButton search({
    MonoIconButtonVariant variant = MonoIconButtonVariant.ghost,
    MonoButtonSize size = MonoButtonSize.md,
    VoidCallback? onPressed,
    String? badge,
    bool tooltip = true,
  }) => MonoIconButton(
    label: 'Search',
    icon: const MonoIcon(MonoIcons.search),
    variant: variant,
    size: size,
    badge: badge,
    tooltip: tooltip,
    onPressed: onPressed ?? () {},
  );

  Widget save({required bool saved, VoidCallback? onPressed}) => MonoIconButton(
    label: 'Save',
    icon: const MonoIcon(MonoIcons.save),
    pressedIcon: const MonoIcon(MonoIcons.saveFilled),
    pressed: saved,
    onPressed: onPressed ?? () {},
  );

  testWidgets('icon-button/role icon-button/name: a screen reader gets a button with the name one time', (
    tester,
  ) async {
    await tester.pumpMono(
      MonoIconButton(
        label: 'Search',
        icon: Semantics(label: 'Lens', child: const MonoIcon(MonoIcons.search)),
        onPressed: () {},
      ),
    );
    expect(
      tester.nodeOf(button()),
      isSemantics(label: 'Search', isButton: true, isEnabled: true, hasTapAction: true, isFocusable: true),
    );
    await tester.hover(button());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.semanticsOf(button()).tooltip, isEmpty);
    expect(tester.spoken(), ['Search']);
  });

  testWidgets('icon-button/tooltip: the tooltip has the name, or the cause of the disabled state', (tester) async {
    await tester.pumpMono(search(badge: 'New results'));
    expect(tip(tester), tester.semanticsOf(button()).label, reason: 'The words of the badge are in the tooltip');
    MonoIconButton disabled(String? reason) => MonoIconButton(
      label: 'Search',
      icon: const MonoIcon(MonoIcons.search),
      disabledReason: reason,
      onPressed: null,
    );
    await tester.pumpMono(disabled('Add a product first'));
    expect(tip(tester), 'Add a product first');
    await tester.tab();
    expect(tester.widget<NameTip>(find.byType(NameTip)).byKey, isTrue, reason: 'A disabled button also shows it');
    await tester.pumpMono(disabled(null));
    expect(tip(tester), 'Search');
    await tester.pumpMono(search(tooltip: false));
    expect(find.byType(NameTip), findsNothing);
  });

  testWidgets('icon-button/keyboard: Tab goes to the button, and Enter and Space press it', (tester) async {
    var presses = 0;
    await tester.pumpMono(search(onPressed: () => presses++));
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(presses, 2);
  });

  testWidgets('icon-button/square icon-button/target icon-button/icon: the density and the size give the box', (
    tester,
  ) async {
    const sides = {
      (MonoDensity.pointer, MonoButtonSize.sm): 28.0,
      (MonoDensity.pointer, MonoButtonSize.md): 32.0,
      (MonoDensity.pointer, MonoButtonSize.lg): 40.0,
      (MonoDensity.touch, MonoButtonSize.sm): 36.0,
      (MonoDensity.touch, MonoButtonSize.md): 44.0,
      (MonoDensity.touch, MonoButtonSize.lg): 52.0,
    };
    for (final MapEntry(key: (density, size), value: side) in sides.entries) {
      await tester.pumpMono(
        search(size: size),
        around: Around(density: density),
      );
      expect(tester.getSize(box()), Size.square(side));
      final target = density == MonoDensity.touch ? 44.0 : 24.0;
      expect(tester.getSize(button()), Size.square(side < target ? target : side));
      expect(tester.getSize(find.byType(MonoIcon)), Size.square(tester.monoAt(button()).size.icon));
      expect(tester.getCenter(find.byType(MonoIcon)), tester.getCenter(box()));
    }
  });

  testWidgets('icon-button/icon: an action with two states has an icon and words for each state', (tester) async {
    await tester.pumpMono(save(saved: false));
    MonoIconData icon() => tester.widget<MonoIcon>(find.byType(MonoIcon)).icon;
    expect(icon(), MonoIcons.save);
    final off = tester.semanticsOf(button());
    await tester.pumpMono(save(saved: true));
    expect(icon(), MonoIcons.saveFilled);
    final on = tester.semanticsOf(button());
    expect(on.label, off.label, reason: 'The name does not change with the state');
    expect(on.value, isNot(off.value));
    expect(off.value, isNotEmpty, reason: 'A phone reads no state for a button that is off');
    expect(tester.nodeOf(button()), isSemantics(isButton: true, isSelected: true, hasToggledState: false));
  });

  testWidgets('icon-button/round icon-button/primary icon-button/destructive: the variant sets the look', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      final mono = MonoTokens(brightness: brightness, density: MonoDensity.touch);
      final color = mono.color;
      final expected = {
        MonoIconButtonVariant.ghost: (null, null, color.fg, mono.radius.md),
        MonoIconButtonVariant.outline: (null, color.line, color.fg, mono.radius.md),
        MonoIconButtonVariant.secondary: (color.selected, color.line, color.fg, mono.radius.md),
        MonoIconButtonVariant.round: (color.raised, null, color.fg2, 22.0),
        MonoIconButtonVariant.primary: (color.primary, null, color.primaryFg, 22.0),
        MonoIconButtonVariant.destructive: (color.dangerSoft, null, color.dangerText, mono.radius.md),
      };
      for (final MapEntry(key: variant, value: (fill, border, icon, radius)) in expected.entries) {
        await tester.pumpMono(
          search(variant: variant),
          around: Around(brightness: brightness),
        );
        Color? visible(Color? value) => value == null || value.a == 0 ? null : value;
        expect(visible(look(tester).color), fill, reason: '$variant');
        expect(visible((look(tester).border! as Border).top.color), border, reason: '$variant');
        expect(look(tester).borderRadius, BorderRadius.circular(radius), reason: '$variant');
        expect(DefaultTextStyle.of(tester.element(find.byType(MonoIcon))).style.color, icon, reason: '$variant');
      }
    }
  });

  testWidgets('icon-button/badge icon-button/direction: the dot is at the top of the end side, and the name tells it', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        search(badge: 'New items'),
        around: Around(direction: direction),
      );
      final shape = tester.getRect(box());
      final mark = tester.getRect(dot());
      expect(mark.size, const Size.square(8));
      expect(mark.top - shape.top, 6);
      expect(direction == TextDirection.ltr ? shape.right - mark.right : mark.left - shape.left, 6);
      final ring = (tester.widget<DecoratedBox>(dot()).decoration as BoxDecoration).boxShadow!.single;
      expect((ring.spreadRadius, ring.color), (2, tester.monoAt(button()).color.bg));
      expect(tester.semanticsOf(button()).label, 'Search, New items');
    }
  });

  testWidgets('icon-button/hover: only a mouse shows the hover state', (tester) async {
    await tester.pumpMono(search());
    final color = tester.monoAt(button()).color;
    expect(look(tester).color!.a, 0);
    await tester.hover(button());
    await tester.pumpAndSettle();
    expect(look(tester).color, color.selected);
  });

  testWidgets('icon-button/press: the button gets smaller in 100 ms', (tester) async {
    await tester.pumpMono(search());
    final finger = await tester.startGesture(tester.getCenter(button()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getRect(box()).width, closeTo(44 * 0.96, 0.01));
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.getRect(box()).width, 44);
  });

  testWidgets('icon-button/press: the fill goes to the pressed color and back, with no lighter or darker flash', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      for (final variant in MonoIconButtonVariant.values) {
        await tester.pumpMono(
          MonoIconButton(label: 'Save', icon: const MonoIcon(MonoIcons.save), variant: variant, onPressed: () {}),
          around: Around(brightness: brightness),
        );
        final button = find.byType(MonoIconButton);
        // A point of the fill at the side of the icon.
        final place = tester.getRect(button).centerLeft + const Offset(6, 0);
        final finger = await tester.startGesture(tester.getCenter(button));
        expect(await tester.lightsAt(place), goesOneWay, reason: '$brightness $variant');
        await finger.up();
        expect(await tester.lightsAt(place), goesOneWay, reason: '$brightness $variant');
      }
    }
  });

  testWidgets('icon-button/focus: the ring shows for the keyboard and not for a press', (tester) async {
    await tester.pumpMono(search(variant: MonoIconButtonVariant.round));
    FocusRing ring() => tester.widget<FocusRing>(box());
    await tester.click(button());
    await tester.pumpAndSettle();
    expect(ring().show, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(ring().show, isTrue);
    expect(ring().radius, 22, reason: 'The ring of a round button is round');
  });

  testWidgets('icon-button/disabled: it has the opacity and the cause, keeps the focus, and does nothing', (
    tester,
  ) async {
    final moments = await tester.pumpMono(
      const MonoIconButton(
        label: 'Delete the photo',
        icon: MonoIcon(MonoIcons.delete),
        disabledReason: 'Select a photo first',
        onPressed: null,
      ),
    );
    expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, tester.monoAt(button()).opacity.disabled);
    await tester.tab();
    expect(
      tester.nodeOf(button()),
      isSemantics(label: 'Delete the photo', hint: 'Select a photo first', isEnabled: false, isFocused: true),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tap(button());
    expect(moments, isEmpty);
  });

  testWidgets('icon-button/motion: the icon of the state fades in, and only the filled icon of Save grows from 0', (
    tester,
  ) async {
    await tester.pumpMono(save(saved: false));
    expect(tester.widget<IconSwap>(find.byType(IconSwap)).pop, isFalse);
    await tester.pumpMono(save(saved: true), settle: false);
    expect(tester.widget<IconSwap>(find.byType(IconSwap)).pop, isTrue);
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byType(MonoIcon), findsNWidgets(2), reason: 'The old icon fades out');
    await tester.pumpAndSettle();
    expect(find.byType(MonoIcon), findsOne);
  });

  testWidgets('icon-button/motion: with reduced motion, nothing moves', (tester) async {
    const around = Around(reducedMotion: true);
    await tester.pumpMono(save(saved: false), around: around);
    await expectNoMovement(tester, box(), change: () => tester.startGesture(tester.getCenter(button())));
    final filled = find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.saveFilled);
    await expectNoMovement(
      tester,
      filled,
      change: () => tester.pumpMono(save(saved: true), around: around, settle: false),
    );
  });

  fingerAndMouse('icon-button/moment: a press emits press, or toggle with the new state', (tester, press) async {
    var presses = 0;
    final moments = await tester.pumpMono(search(onPressed: () => presses++));
    await press(button());
    await tester.pumpMono(save(saved: false, onPressed: () => presses++), moments: moments);
    await press(button());
    await tester.pumpMono(save(saved: true, onPressed: () => presses++), moments: moments);
    await press(button());
    await tester.pumpAndSettle();
    expect(presses, 3);
    expect(moments, [
      moment(MonoMoment.press, 'icon-button'),
      moment(MonoMoment.toggle, 'icon-button', variant: 'on'),
      moment(MonoMoment.toggle, 'icon-button', variant: 'off'),
    ]);
  });

  testWidgets('icon-button/no-direct-feedback: the button calls no service of the platform', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(search());
    calls.clear();
    await tester.tap(button());
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  testWidgets('the end in the middle of the motion gives no error', (tester) async {
    await tester.pumpMono(save(saved: false));
    await tester.pumpMono(save(saved: true), settle: false);
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pumpMono(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  // n/a icon-button/forced-colors: Flutter has no forced colors.

  testWidgets('icon-button/hover: on an area with a tint, a ghost button has a fill that shows', (tester) async {
    for (final tinted in [false, true]) {
      await tester.pumpMono(
        TintedArea(
          tinted: tinted,
          child: MonoIconButton(
            key: UniqueKey(),
            label: 'Close',
            icon: const MonoIcon(MonoIcons.close),
            onPressed: () {},
          ),
        ),
      );
      final mouse = await tester.hover(find.byType(MonoIconButton));
      await tester.pumpAndSettle();
      final color = tester.monoAt(find.byType(MonoIconButton)).color;
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(MonoIconButton), matching: find.byType(DecoratedBox)).first,
      );
      final fill = (box.decoration as BoxDecoration).color;
      expect(fill == color.hoverOnFill, tinted);
      await mouse.removePointer();
    }
  });

  testWidgets('icon-button/name: an empty label tells the developer', (tester) async {
    await tester.pumpMono(
      MonoIconButton(label: ' ', onPressed: () {}, icon: const MonoIcon(MonoIcons.search)),
      settle: false,
    );
    expect('${tester.takeException()}', contains('needs a label'));
  });

  testWidgets('a button that shows and hides a part tells its state', (tester) async {
    for (final expanded in [true, false]) {
      await tester.pumpMono(
        MonoIconButton(
          label: 'Navigation',
          icon: const MonoIcon(MonoIcons.close),
          expanded: expanded,
          onPressed: () {},
        ),
      );
      expect(
        tester.getSemantics(find.byType(Pressable)),
        isSemantics(label: 'Navigation', value: expanded ? 'Open' : 'Closed', isExpanded: expanded),
      );
    }
  });

  testWidgets('a bar can give a larger icon to its buttons', (tester) async {
    await tester.pumpMono(
      IconSize(
        size: 24,
        child: MonoIconButton(icon: const MonoIcon(MonoIcons.close), label: 'Close', onPressed: () {}),
      ),
    );
    expect(tester.getSize(find.byType(MonoIcon)), const Size.square(24));
  });

  final samples = <String, WidgetBuilder>{
    for (final variant in MonoIconButtonVariant.values) variant.name: (_) => search(variant: variant),
    'small with a dot': (_) => search(size: MonoButtonSize.sm, badge: 'New items'),
    'two states': (_) => save(saved: true),
    'disabled': (_) =>
        const MonoIconButton(label: 'More', icon: MonoIcon(MonoIcons.more), disabledReason: 'Wait', onPressed: null),
  };
  sizeTests('icon-button', samples);
  targetTests('icon-button', samples);
  contrastTests('icon-button', samples);
}

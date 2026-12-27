import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/key_sign.dart';
import 'package:monorithm_ui/src/base/media_button.dart';
import 'package:monorithm_ui/src/base/text_style.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../common/common_tests.dart';

void main() {
  group('MediaButton', () {
    Widget button({
      MediaButtonLook look = MediaButtonLook.round,
      VoidCallback? onPressed,
      bool? toggled,
      double? size,
      String? reason,
    }) => MediaButton(
      source: 'icon-button',
      label: 'Play',
      look: look,
      size: size,
      toggled: toggled,
      disabledReason: reason,
      onPressed: onPressed,
      icon: const MonoIcon(MonoIcons.play),
    );

    Color fill(WidgetTester tester) => tester
        .widgetList<DecoratedBox>(find.descendant(of: find.byType(MediaButton), matching: find.byType(DecoratedBox)))
        .map((box) => (box.decoration as BoxDecoration).color)
        .nonNulls
        .last;

    testWidgets('the colors do not change with the theme', (tester) async {
      for (final brightness in Brightness.values) {
        for (final look in MediaButtonLook.values) {
          await tester.pumpMono(
            button(look: look, onPressed: () {}),
            around: Around(brightness: brightness),
          );
          final color = tester.monoAt(find.byType(MediaButton)).color;
          expect(fill(tester).a, look == MediaButtonLook.round ? closeTo(color.mediaScrim.a, 0.01) : 0);
          final text = tester.element(find.byType(MonoIcon));
          expect(DefaultTextStyle.of(text).style.color, isSameColorAs(color.mediaFg));
        }
      }
    });

    testWidgets('a mouse, a press, and the state on change the fill', (tester) async {
      for (final look in [MediaButtonLook.round, MediaButtonLook.flat]) {
        await tester.pumpMono(button(look: look, onPressed: () {}));
        final color = tester.monoAt(find.byType(MediaButton)).color;
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(find.byType(MediaButton)));
        await tester.pumpAndSettle();
        final round = look == MediaButtonLook.round;
        expect(fill(tester), isSameColorAs(round ? color.mediaShade : color.mediaHover));
        await mouse.down(tester.getCenter(find.byType(MediaButton)));
        await tester.pumpAndSettle();
        expect(fill(tester), isSameColorAs(round ? color.mediaShade : color.mediaSelected));
        await mouse.up();
        await mouse.removePointer();
        await tester.pumpAndSettle();
      }
      await tester.pumpMono(button(look: MediaButtonLook.flat, toggled: true, onPressed: () {}));
      expect(fill(tester), isSameColorAs(tester.monoAt(find.byType(MediaButton)).color.mediaSelected));
      expect(tester.semanticsOf(find.byType(MediaButton)).flagsCollection.isToggled, ui.Tristate.isTrue);
    });

    testWidgets('it has its name, its target, and its moment; and it tells why it is disabled', (tester) async {
      var presses = 0;
      final moments = await tester.pumpMono(button(size: 24, onPressed: () => presses++));
      expect(tester.getSize(find.byType(MediaButton)), const Size.square(44));
      expect(tester.semanticsOf(find.byType(MediaButton)).label, 'Play');
      await tester.tapAt(tester.getCenter(find.byType(MediaButton)) + const Offset(20, 0));
      expect(presses, 1);
      expect(moments, hasLength(1));
      await tester.pumpMono(button(reason: 'The video loads'));
      await tester.tap(find.byType(MediaButton));
      final data = tester.semanticsOf(find.byType(MediaButton));
      expect((data.flagsCollection.isEnabled, data.hint), (ui.Tristate.isFalse, 'The video loads'));
      expect(presses, 1);
    });

    testWidgets('a key shows the ring for a photo', (tester) async {
      await tester.pumpMono(button(onPressed: () {}));
      await tester.tab();
      final ring = tester.widget<FocusRing>(find.byType(FocusRing));
      expect((ring.show, ring.form), (true, FocusRingForm.media));
    });
  });

  group('KeySign', () {
    testWidgets('the signs of the platform, always from left to right', (tester) async {
      for (final (platform, texts) in [
        (TargetPlatform.macOS, ['\u2318', '\u21e7', 'K']),
        (TargetPlatform.windows, ['Ctrl', 'Shift', 'K']),
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        await tester.pumpMono(
          KeySign(const ['mod', 'shift', 'K'], key: ValueKey(platform)),
          around: const Around(direction: TextDirection.rtl),
        );
        debugDefaultTargetPlatformOverride = null;
        final found = tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).toList();
        expect(found, texts);
        expect(tester.getCenter(find.text(texts.first)).dx, lessThan(tester.getCenter(find.text('K')).dx));
      }
    });

    testWidgets('the key cap has a line at its bottom edge only, and the mono font', (tester) async {
      await tester.pumpMono(const KeySign(['K']));
      final color = tester.monoAt(find.byType(KeySign)).color;
      final cap = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(KeySign), matching: find.byType(DecoratedBox)),
      );
      final look = cap.decoration as BoxDecoration;
      final border = look.border! as Border;
      expect(look.color, isSameColorAs(color.selected));
      expect((border.top, border.left, border.right), (BorderSide.none, BorderSide.none, BorderSide.none));
      expect((border.bottom.width, border.bottom.color), (1, color.lineStrong));
      final style = tester.widget<Text>(find.text('K')).style!;
      final code = textStyleOf(tester.element(find.text('K')), MonoTextSize.micro, code: true);
      expect((style.fontSize, style.fontFamily), (10.5, code.fontFamily));
      expect(tester.getSize(find.byType(KeySign)), const Size(18, 18));
    });

    testWidgets('it grows with the text size, and a screen reader reads only its words', (tester) async {
      await tester.pumpMono(const KeySign(['K']));
      final size = tester.getSize(find.byType(KeySign));
      expect(tester.spoken(), isEmpty);
      await tester.pumpMono(const KeySign(['mod', 'K'], semanticLabel: 'Control K'), around: const Around(textSize: 3));
      expect(tester.getSize(find.byType(KeySign)).height, greaterThan(size.height * 1.5));
      expect(tester.spoken(), ['Control K']);
      expect(tester.takeException(), isNull);
    });
  });
}

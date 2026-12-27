import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/feedback/moments.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import 'mono_tester.dart';

export 'mono_tester.dart';

/// Shows each sample in a narrow phone, with each text size, in the two directions, the two themes, and with more contrast.
/// A text that does not fit gives an error of Flutter, and the test fails.
///
/// A sample must have long texts, as a translation has them. [examine] can look at more, for example at the place of a
/// part.
void sizeTests(
  String component,
  Map<String, WidgetBuilder> samples, {
  Future<void> Function(WidgetTester tester, String sample, Around around)? examine,
}) {
  const start = Around(size: Windows.narrow);
  final all = [
    for (final textSize in [1.0, 1.3, 1.6, 2.0])
      for (final direction in TextDirection.values) start.copyWith(textSize: textSize, direction: direction),
    start.copyWith(brightness: Brightness.light),
    start.copyWith(moreContrast: true),
    start.copyWith(size: Windows.landscape, textSize: 2),
    start.copyWith(size: Windows.desktop, density: MonoDensity.pointer),
  ];
  for (final MapEntry(key: name, value: build) in samples.entries) {
    testWidgets('$component sizes: $name', (tester) async {
      for (final around in all) {
        await tester.pumpMono(
          SingleChildScrollView(child: Builder(builder: build)),
          around: around,
          alignment: Alignment.topCenter,
          settle: false,
        );
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull, reason: '$name: $around');
        await examine?.call(tester, name, around);
      }
    });
  }
}

/// Each target is as large as the minimum target of the density, and each target has a name.
void targetTests(String component, Map<String, WidgetBuilder> samples) {
  for (final MapEntry(key: name, value: build) in samples.entries) {
    testWidgets('$component targets: $name', (tester) async {
      for (final density in MonoDensity.values) {
        await tester.pumpMono(
          Builder(builder: build),
          around: Around(density: density),
          settle: false,
        );
        await tester.pump(const Duration(seconds: 1));
        final side = MonoTokens(density: density).size.targetMin;
        await expectLater(
          tester,
          meetsGuideline(MinimumTapTargetGuideline(size: Size.square(side), link: 'WCAG 2.5.8')),
          reason: '$name: $density',
        );
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: name);
      }
    });
  }
}

/// The text has a contrast of 4.5 or more in the two themes.
void contrastTests(String component, Map<String, WidgetBuilder> samples) {
  for (final MapEntry(key: name, value: build) in samples.entries) {
    testWidgets('$component contrast: $name', (tester) async {
      for (final brightness in Brightness.values) {
        await tester.pumpMono(
          Builder(builder: build),
          around: Around(brightness: brightness),
          settle: false,
        );
        await tester.pump(const Duration(seconds: 1));
        await expectLater(tester, meetsGuideline(textContrastGuideline), reason: '$name: ${brightness.name}');
      }
    });
  }
}

/// Runs [body] two times: with a finger and with a mouse. A finger does not move the focus, and a mouse does.
void fingerAndMouse(
  String description,
  Future<void> Function(WidgetTester tester, Future<void> Function(Finder finder) press) body,
) {
  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('$description (${kind == PointerDeviceKind.touch ? 'finger' : 'mouse'})', (tester) async {
      await body(tester, (finder) async {
        await tester.tap(finder, kind: kind);
        await tester.pump();
      });
    });
  }
}

/// Back closes only the top surface. [open] opens the surface from its trigger, and [surface] finds it.
///
/// The surface is in a page with a question before it closes, in a second navigator.
void backTests(
  String component, {
  required WidgetBuilder page,
  required Future<void> Function(WidgetTester tester) open,
  required Finder Function() surface,
  Around around = const Around(),
}) {
  Future<int Function()> show(WidgetTester tester) async {
    var questions = 0;
    await tester.pumpMono(
      Navigator(
        onGenerateRoute: (settings) => PageRouteBuilder<void>(
          settings: settings,
          pageBuilder: (context, _, _) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) questions++;
            },
            child: Center(child: Builder(builder: page)),
          ),
        ),
      ),
      around: around,
      alignment: null,
    );
    await open(tester);
    await tester.pumpAndSettle();
    expect(surface(), findsOneWidget, reason: 'The surface is open');
    return () => questions;
  }

  testWidgets('$component back: closes only the surface', (tester) async {
    final questions = await show(tester);
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(surface(), findsNothing);
    expect(questions(), 0, reason: 'The page got no Back');
  });

  testWidgets('$component back: two quick presses close one surface', (tester) async {
    final questions = await show(tester);
    await tester.systemBack();
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(surface(), findsNothing);
    expect(questions(), lessThanOrEqualTo(1));
  });

  testWidgets('$component back: Escape closes only the surface', (tester) async {
    final questions = await show(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(surface(), findsNothing);
    expect(questions(), 0);
  });
}

/// The theme, the density, the direction, and the text size change while a surface is open. The surface stays open and gets
/// the new values. [content] finds a widget in the surface.
void changeTests(
  String component, {
  required WidgetBuilder page,
  required Future<void> Function(WidgetTester tester) open,
  required Finder Function() content,
  Around around = const Around(),
}) {
  testWidgets('$component changes while it is open', (tester) async {
    final moments = <MonoMomentEvent>[];
    Future<void> show(Around around) => tester.pumpMono(
      Center(child: Builder(builder: page)),
      around: around,
      moments: moments,
      alignment: null,
    );
    await show(around);
    await open(tester);
    await tester.pumpAndSettle();
    expect(content(), findsOneWidget);
    for (final next in [
      around.copyWith(brightness: Brightness.light),
      around.copyWith(density: MonoDensity.pointer),
      around.copyWith(direction: TextDirection.rtl),
      around.copyWith(textSize: 2),
      around.copyWith(size: around.size.flipped),
    ]) {
      await show(next);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$next');
      expect(content(), findsOneWidget, reason: 'The surface stays open: $next');
      final mono = tester.monoAt(content());
      expect(mono.brightness, next.brightness);
      expect(mono.density, next.density);
      expect(Directionality.of(tester.element(content())), next.direction);
    }
  });
}

/// With reduced motion, the place and the size of [part] do not change from the first frame of a change to the last one.
Future<void> expectNoMovement(
  WidgetTester tester,
  Finder part, {
  required Future<void> Function() change,
  Duration time = const Duration(milliseconds: 600),
}) async {
  await change();
  await tester.pump();
  if (part.evaluate().isEmpty) await tester.pump(const Duration(milliseconds: 1));
  final first = tester.getRect(part);
  for (var passed = Duration.zero; passed < time; passed += const Duration(milliseconds: 50)) {
    await tester.pump(const Duration(milliseconds: 50));
    if (part.evaluate().isEmpty) return;
    expect(tester.getRect(part), first, reason: 'after $passed');
  }
}

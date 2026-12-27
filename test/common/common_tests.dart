import 'dart:async';
import 'dart:ui' as ui;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/text_entry.dart';
import 'package:monorithm_ui/src/feedback/moments.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import 'mono_tester.dart';

export 'field_tests.dart';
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
          // At the center, a sample with an odd height starts at half a pixel, and its colors mix with the page.
          alignment: Alignment.topCenter,
          settle: false,
        );
        await tester.pump(const Duration(seconds: 1));
        await expectTextContrast(tester, reason: '$name: ${brightness.name}');
      }
    });
  }
}

/// Each text on the screen has a contrast of 4.5 or more with the color behind it, and a large text of 3 or more.
///
/// The color of a text comes from its style. The guideline of Flutter reads it from the pixels, and small letters have
/// different pixels on each system. A text with an opacity is disabled or in a motion, thus the check does not include it.
Future<void> expectTextContrast(WidgetTester tester, {String? reason}) async {
  final view = tester.binding.renderViews.first;
  final ratio = view.flutterView.devicePixelRatio;
  final bounds = Offset.zero & (view.paintBounds.size / ratio);
  late final ui.Image image;
  late final ByteData pixels;
  await tester.runAsync(() async {
    image = await (view.debugLayer! as OffsetLayer).toImage(view.paintBounds, pixelRatio: 1 / ratio);
    pixels = (await image.toByteData())!;
  });
  addTearDown(image.dispose);

  // The color with the most pixels.
  Color behind(Rect rect) {
    final counts = <int, int>{};
    for (var y = rect.top.floor(); y < rect.bottom.ceil() && y < image.height; y++) {
      for (var x = rect.left.floor(); x < rect.right.ceil() && x < image.width; x++) {
        final rgba = pixels.getUint32((y * image.width + x) * 4);
        counts[rgba] = (counts[rgba] ?? 0) + 1;
      }
    }
    final most = counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    return Color.fromARGB(255, most >> 24 & 255, most >> 16 & 255, most >> 8 & 255);
  }

  final errors = <String>[];
  void check(RenderBox box, InlineSpan span, TextStyle around, TextScaler scaler) {
    if (span is! TextSpan) return;
    final style = around.merge(span.style);
    if (span.text?.trim().isNotEmpty ?? false) {
      final rect = MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
      final visible = Rect.fromLTRB(
        rect.left / ratio,
        rect.top / ratio,
        rect.right / ratio,
        rect.bottom / ratio,
      ).intersect(bounds);
      if (visible.width >= 1 && visible.height >= 1) {
        final back = behind(visible);
        final front = Color.alphaBlend(style.color ?? const Color(0xffffffff), back);
        final (a, b) = (front.computeLuminance() + 0.05, back.computeLuminance() + 0.05);
        final contrast = a > b ? a / b : b / a;
        final size = scaler.scale(style.fontSize ?? 14);
        final isLarge = size >= 24 || size >= 18.66 && (style.fontWeight ?? FontWeight.normal).value >= 700;
        if (contrast < (isLarge ? 3 : 4.5) - 0.005) {
          errors.add('"${span.text}": ${contrast.toStringAsFixed(2)}, $front on $back');
        }
      }
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      check(box, child, style, scaler);
    }
  }

  void visit(RenderObject object) {
    if (object is RenderOpacity && object.opacity < 1 || object is RenderAnimatedOpacity && object.opacity.value < 1) {
      return;
    }
    if (object is RenderParagraph) check(object, object.text, const TextStyle(), object.textScaler);
    if (object is RenderEditable && object.text != null) {
      check(object, object.text!, const TextStyle(), object.textScaler);
    }
    object.visitChildrenForSemantics(visit);
  }

  visit(view);
  expect(errors, isEmpty, reason: reason);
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

/// The item with the focus goes away: one time after a key, one time after a press. The focus then stays near the item, and
/// it never goes to a text field after a press, because this opens the keyboard of a phone. A key that the user holds down
/// removes one item only.
///
/// [build] shows the items, and [remove] finds the control that removes one of them. [key] is the key that removes the item
/// with the focus.
void removalTests(
  String component, {
  required Widget Function(List<String> items, ValueChanged<String> onRemove) build,
  required Finder Function(String item) remove,
  LogicalKeyboardKey key = LogicalKeyboardKey.enter,
  Around around = const Around(),
}) {
  Future<List<String>> show(WidgetTester tester, List<String> items) async {
    final left = [...items];
    final text = TextEditingController();
    final node = FocusNode();
    addTearDown(text.dispose);
    addTearDown(node.dispose);
    await tester.pumpMono(
      FocusHome(
        label: 'Page',
        child: StatefulBuilder(
          builder: (context, setState) => Column(
            children: [
              build([...left], (item) => setState(() => left.remove(item))),
              TextEntry(controller: text, focusNode: node),
            ],
          ),
        ),
      ),
      around: around,
    );
    return left;
  }

  FocusNode? focus() => FocusManager.instance.primaryFocus;
  bool isLost() => focus() == null || focus()!.context == null || focus() is FocusScopeNode;

  testWidgets('$component focus: after a key, it goes to a control near the item that goes away', (tester) async {
    final items = await show(tester, ['Alpha', 'Beta', 'Gamma']);
    focusIn(tester, remove('Beta'));
    await tester.pump();
    await tester.sendKeyDownEvent(key);
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.sendKeyRepeatEvent(key);
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.sendKeyUpEvent(key);
    await tester.pumpAndSettle();
    expect(items, ['Alpha', 'Gamma'], reason: 'A key that the user holds down removes one item only');
    expect(isLost(), isFalse, reason: 'The focus is not lost');
    expect(focus()!.rect.overlaps(Offset.zero & around.size), isTrue);

    // The last items.
    for (var i = 0; i < 2; i++) {
      focusIn(tester, remove(items.first));
      await tester.pump();
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(isLost(), isFalse, reason: 'The focus is not lost after the item ${2 + i}');
    }
    expect(items, isEmpty);
  });

  testWidgets('$component focus: after a press, it does not go to a text field', (tester) async {
    final items = await show(tester, ['Alpha', 'Beta', 'Gamma']);
    for (final item in [...items]) {
      focusIn(tester, remove(item));
      await tester.pump();
      await tester.tap(remove(item));
      await tester.pumpAndSettle();
      expect(items, isNot(contains(item)));
      expect(isLost(), isFalse, reason: 'The focus is not lost');
      expect(tester.testTextInput.isVisible, isFalse, reason: 'The keyboard stays closed');
    }
  });
}

/// Gives the focus to the first control in [finder] that can have it.
void focusIn(WidgetTester tester, Finder finder) {
  FocusNode? found;
  void visit(Element element) {
    if (found != null) return;
    if (element.widget case Focus(:final focusNode?) when focusNode.canRequestFocus && !focusNode.skipTraversal) {
      found = focusNode;
      return;
    }
    element.visitChildren(visit);
  }

  visit(tester.element(finder));
  (found ?? Focus.of(tester.element(finder))).requestFocus();
}

/// The list changes while an item is active. The same item stays active, thus Enter does not start a different one.
///
/// [build] shows the items, and calls `onChosen` for the item of Enter. [open] opens the list, and [reach] makes the item
/// `Beta` active, for example with two arrow keys.
void changingListTests(
  String component, {
  required Widget Function(List<String> items, ValueChanged<String> onChosen) build,
  Future<void> Function(WidgetTester tester)? open,
  required Future<void> Function(WidgetTester tester) reach,
  Around around = const Around(),
}) {
  Future<List<String>> choose(WidgetTester tester, List<String> later) async {
    final chosen = <String>[];
    late StateSetter change;
    var items = ['Alpha', 'Beta', 'Gamma'];
    await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) {
          change = setState;
          return build(items, chosen.add);
        },
      ),
      around: around,
    );
    await open?.call(tester);
    await tester.pumpAndSettle();
    await reach(tester);
    await tester.pump();
    change(() => items = later);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    return chosen;
  }

  testWidgets('$component late data: the active item stays active when items come before it', (tester) async {
    expect(await choose(tester, ['New', 'Alpha', 'Beta', 'Gamma']), ['Beta']);
  });

  testWidgets('$component late data: Enter starts no other item when the active item goes away', (tester) async {
    expect(await choose(tester, ['Alpha', 'Gamma']), isNot(contains('Beta')));
  });
}

/// The answers of a search come in a different sequence. Only the answer of the last question shows, and an answer that comes
/// after the end of the component does nothing.
///
/// [build] shows a component that calls `load` for a text. [search] writes a text and waits until the component asks.
/// [result] finds an item of the answer.
void lateAnswerTests(
  String component, {
  required Widget Function(Future<List<String>> Function(String query) load) build,
  required Future<void> Function(WidgetTester tester, String query) search,
  Finder Function(String item)? result,
  Around around = const Around(),
}) {
  final shown = result ?? (item) => find.textContaining(item);
  late Map<String, Completer<List<String>>> asks;
  Future<List<String>> load(String query) => (asks[query] = Completer()).future;

  testWidgets('$component late data: only the answer of the last question shows', (tester) async {
    asks = {};
    await tester.pumpMono(build(load), around: around, settle: false);
    await search(tester, 'al');
    await search(tester, 'be');
    expect(asks.keys, containsAll(['al', 'be']));
    asks['be']!.complete(['Beta']);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    asks['al']!.complete(['Alpha']);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(shown('Beta'), findsWidgets);
    expect(shown('Alpha'), findsNothing);
  });

  testWidgets('$component late data: an old error does not hide the new answer', (tester) async {
    asks = {};
    await tester.pumpMono(build(load), around: around, settle: false);
    await search(tester, 'al');
    await search(tester, 'be');
    asks['be']!.complete(['Beta']);
    await tester.pump();
    asks['al']!.completeError(StateError('No connection'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(shown('Beta'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('$component late data: an answer after the end of the component does nothing', (tester) async {
    asks = {};
    await tester.pumpMono(build(load), around: around, settle: false);
    await search(tester, 'al');
    await tester.pumpMono(const SizedBox(), around: around);
    asks['al']!.complete(['Alpha']);
    await tester.pump(const Duration(seconds: 10));
    expect(tester.takeException(), isNull);
  });
}

/// The component goes out of the tree in the middle of its work, 60 ms after [act], and it leaves no timer and no error.
void endTests(
  String component, {
  required WidgetBuilder build,
  required Future<void> Function(WidgetTester tester) act,
  Around around = const Around(),
}) {
  testWidgets('$component end: it can go away in the middle of a motion', (tester) async {
    await tester.pumpMono(Builder(builder: build), around: around, settle: false);
    await act(tester);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpMono(const SizedBox(), around: around, settle: false);
    await tester.pump(const Duration(seconds: 30));
    expect(tester.takeException(), isNull);
  });
}

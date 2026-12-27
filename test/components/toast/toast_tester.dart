import 'dart:ui' show Tristate;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/announcer.dart';
import 'package:monorithm_ui/src/components/toast/toast_item.dart';

import '../../common/common_tests.dart';

/// A computer.
const Around desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);

/// A phone.
const Around phone = Around(size: Windows.phone);

/// The key of the page below the toasts.
final GlobalKey pageKey = GlobalKey();

/// A page with a button at the top and a button at the bottom.
class ToastPage extends StatelessWidget {
  /// Makes the page.
  const ToastPage({super.key, this.onBottom, this.hasTop = true});

  /// The press on the button at the bottom.
  final VoidCallback? onBottom;

  /// False: a text is at the place of the button at the top.
  final bool hasTop;

  @override
  Widget build(BuildContext context) => Column(
    key: pageKey,
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      if (hasTop) MonoButton(onPressed: () {}, child: const Text('Top')) else const Text('No button'),
      MonoButton(onPressed: onBottom ?? () {}, child: const Text('Bottom')),
    ],
  );
}

/// The toasts of the page.
MonoToasts toasts() => MonoToasts.of(pageKey.currentContext!);

/// An action that does nothing.
final MonoToastAction undo = MonoToastAction(label: 'Undo', onPressed: () {});

/// The toast with [title].
Finder toast(String title) => find.ancestor(of: find.text(title), matching: find.byType(ToastItem));

/// The button with [label].
Finder button(String label) => find.widgetWithText(MonoButton, label);

/// The close buttons.
final Finder close = find.byType(MonoIconButton);

/// The surfaces of the toasts.
final Finder surface = find.descendant(
  of: find.byType(ToastItem),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        ((widget.decoration as BoxDecoration).boxShadow?.length ?? 0) > 1,
  ),
);

/// True when a control has the keyboard focus.
bool hasFocus(WidgetTester tester, Finder finder) =>
    tester.semanticsOf(finder).flagsCollection.isFocused == Tristate.isTrue;

/// Shows [child] below the toasts. With no [supportsAnnounce], the messages go to the live region.
Future<List<MonoMomentEvent>> page(
  WidgetTester tester, {
  Around around = desktop,
  Widget child = const ToastPage(),
  bool supportsAnnounce = false,
}) async {
  if (!tester.platformDispatcher.accessibilityFeatures.supportsAnnounce || supportsAnnounce) {
    return tester.pumpMono(child, around: around, alignment: null);
  }
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  return tester.pumpMono(child, around: around, alignment: null);
}

/// Shows a toast, and waits for the end of its entrance.
Future<MonoToast> show(
  WidgetTester tester, {
  MonoToastTone tone = MonoToastTone.success,
  String title = 'Product hidden',
  String? text,
  MonoToastAction? action,
  VoidCallback? onDismiss,
}) async {
  final result = toasts().show(tone: tone, title: title, text: text, action: action, onDismiss: onDismiss);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 300));
  return result;
}

/// Waits, with a frame at each change of the announcer.
Future<void> wait(WidgetTester tester, int seconds) => frames(tester, milliseconds: seconds * 1000, step: 250);

/// Waits, with a frame after each [step].
Future<void> frames(WidgetTester tester, {int milliseconds = 500, int step = 50}) async {
  for (var i = 0; i < milliseconds; i += step) {
    await tester.pump(Duration(milliseconds: step));
  }
}

/// The messages of the live regions, in their sequence. A message that comes again is there two times.
List<String> listen(WidgetTester tester) {
  final messages = <String>[];
  final last = <Element, String>{};
  void each(Duration _) {
    final regions = find.descendant(
      of: find.byType(AnnouncerHost),
      matching: find.byWidgetPredicate((widget) => widget is Semantics && (widget.properties.liveRegion ?? false)),
    );
    for (final region in regions.evaluate()) {
      final label = (region.widget as Semantics).properties.label ?? '';
      if (label.isNotEmpty && label != last[region]) messages.add(label);
      last[region] = label;
    }
    WidgetsBinding.instance.addPostFrameCallback(each);
  }

  WidgetsBinding.instance.addPostFrameCallback(each);
  return messages;
}

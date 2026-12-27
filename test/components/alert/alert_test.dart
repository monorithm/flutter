import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/text_entry.dart';
import 'package:monorithm_ui/src/base/tone.dart';
import 'package:monorithm_ui/src/components/alert/alert.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import '../../common/letters.dart';

// n/a alert/forced-colors: Flutter has no forced colors.
// n/a alert/car: this package has no car display.
// n/a alert/watch: this package has no watch.
// n/a alert/xr: this package has no headset.
// n/a alert/danger-use: the app selects the tone.
// n/a alert/title: the app writes the title.
// n/a alert/action-solves: the app selects the action.
// n/a alert/banner-position: the app puts the banner in its page.
// n/a alert/use: the app selects the variant.

const _tones = [MonoTone.info, MonoTone.success, MonoTone.warning, MonoTone.danger];
const _title = 'The payment did not complete';
const _text = 'Use a different card, or try again.';
const _wide = Around(size: Size(1024, 768));

void main() {
  Finder alert() => find.byType(MonoAlert);
  Finder close() => find.byType(MonoIconButton);
  Rect box(WidgetTester tester, String words) => tester.getRect(find.text(words));
  Rect lookOf(WidgetTester tester, Finder button) =>
      tester.getRect(find.descendant(of: button, matching: find.byType(DecoratedBox)).first);
  BoxDecoration fill(WidgetTester tester) =>
      tester.widget<DecoratedBox>(find.descendant(of: alert(), matching: find.byType(DecoratedBox)).first).decoration
          as BoxDecoration;
  TextStyle style(WidgetTester tester, String words) => tester
      .renderObject<RenderParagraph>(find.descendant(of: find.text(words), matching: find.byType(RichText)))
      .text
      .style!;
  bool hasFocus(Finder finder) => find
      .descendant(of: finder, matching: find.byElementPredicate((it) => it == primaryFocus?.context))
      .evaluate()
      .isNotEmpty;

  /// The messages for a screen reader, with a sign before each one that stops the speech.
  List<String> listen(WidgetTester tester) {
    final log = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(SystemChannels.accessibility, (
      message,
    ) async {
      final data = (message! as Map)['data'] as Map;
      if ((message as Map)['type'] == 'announce') {
        log.add('${data['assertiveness'] == 1 ? '!' : ''}${data['message']}');
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
        SystemChannels.accessibility,
        null,
      ),
    );
    return log;
  }

  MonoAlert inline(MonoTone tone, {MonoAlertAction? action, String title = _title, String text = _text}) =>
      MonoAlert(tone: tone, title: title, text: text, action: action);
  MonoAlert banner({
    MonoTone tone = MonoTone.danger,
    MonoAlertAction? action,
    String title = _title,
    String text = _text,
    VoidCallback? onDismiss,
    bool blocking = false,
    bool? actionBelow,
  }) => MonoAlert.banner(
    tone: tone,
    icon: tone == MonoTone.neutral ? const MonoIcon(MonoIcons.offline) : null,
    title: title,
    text: text,
    secondLine: 'The order stays open.',
    action: action,
    onDismiss: onDismiss,
    blocking: blocking,
    actionBelow: actionBelow,
  );
  MonoAlertAction retry([VoidCallback? onPressed]) =>
      MonoAlertAction(label: 'Try again', onPressed: onPressed ?? () {});

  testWidgets('alert/role: danger is an alert, and the other tones are a status', (tester) async {
    for (final tone in _tones) {
      for (final it in [inline(tone), banner(tone: tone)]) {
        await tester.pumpMono(KeyedSubtree(key: UniqueKey(), child: it));
        final node = tester.getSemantics(find.text(_title));
        expect(node.role, tone == MonoTone.danger ? SemanticsRole.alert : SemanticsRole.status);
        expect(node.label, startsWith('$_title\n$_text'));
      }
    }
  });

  /// The messages of the live region, one after the other, in [seconds].
  Future<List<String>> heard(WidgetTester tester, {int seconds = 8}) async {
    final log = <String>[];
    for (var i = 0; i < seconds * 10; i++) {
      for (final it in tester.widgetList<Semantics>(find.byType(Semantics))) {
        final label = it.properties.label;
        if (it.properties.liveRegion == true &&
            label != null &&
            label.isNotEmpty &&
            (log.isEmpty || log.last != label)) {
          log.add(label);
        }
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    return log;
  }

  testWidgets('alert/announce: two alerts that show at the same time are both told where the live region tells them', (
    tester,
  ) async {
    // As on a system that has no announcement for an app: all goes through the live region.
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpMono(
      const Column(
        children: [
          MonoAlert(title: 'First', text: 'Text'),
          MonoAlert(tone: MonoTone.danger, title: 'Second', text: 'Text'),
          MonoAlert(tone: MonoTone.danger, title: 'Third', text: 'Text'),
        ],
      ),
      settle: false,
    );
    final log = await heard(tester);
    for (final title in ['First', 'Second', 'Third']) {
      expect(log.where((it) => it.contains(title)), hasLength(1), reason: '$title in $log');
    }
  });

  testWidgets('alert/announce: one time, danger stops the speech, and a turn of the phone tells nothing', (
    tester,
  ) async {
    final log = listen(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(supportsAnnounce: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpMono(banner(action: retry()));
    await tester.pump(const Duration(seconds: 2));
    final told = log.where((it) => it.contains(_title)).toList();
    expect(told, hasLength(1));
    expect(told.single, startsWith('!'));
    expect(told.single, contains(_text));
    await tester.pumpMono(banner(action: retry()), around: _wide);
    await tester.pump(const Duration(seconds: 2));
    expect(log.where((it) => it.contains(_title)), hasLength(1));
    log.clear();
    await tester.pumpMono(
      KeyedSubtree(
        key: UniqueKey(),
        child: inline(MonoTone.info, title: 'A new version'),
      ),
    );
    expect(tester.getSemantics(find.text('A new version')).label, contains(_text));
    expect(log.where((it) => it.startsWith('!')), isEmpty);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('alert/tone-sign alert/icon alert/icon-style: each tone has its icon on the line of the title', (
    tester,
  ) async {
    for (final density in MonoDensity.values) {
      for (final (tone, icon) in [
        (MonoTone.info, MonoIcons.info),
        (MonoTone.success, MonoIcons.success),
        (MonoTone.warning, MonoIcons.warning),
        (MonoTone.danger, MonoIcons.error),
        (MonoTone.neutral, MonoIcons.offline),
      ]) {
        await tester.pumpMono(
          banner(tone: tone),
          around: Around(density: density),
        );
        final color = tester.monoAt(alert()).color;
        final sign = tester.widget<MonoIcon>(find.byType(MonoIcon));
        expect(sign.icon, icon);
        expect(tester.getSize(find.byType(MonoIcon)), Size.square(density == MonoDensity.touch ? 20 : 16));
        expect(DefaultTextStyle.of(tester.element(find.byType(MonoIcon))).style.color, switch (tone) {
          MonoTone.info => color.accentText,
          MonoTone.success => color.successText,
          MonoTone.warning => color.warningText,
          MonoTone.danger => color.dangerText,
          _ => color.fg2,
        });
        final title = box(tester, _title);
        expect(tester.getCenter(find.byType(MonoIcon)).dy, moreOrLessEquals(title.center.dy, epsilon: 0.5));
        expect(tester.getSemantics(find.text(_title)).label, startsWith(_title));
      }
    }
  });

  testWidgets('alert/fill alert/shape: the soft color of the tone, the corners, no border, and no shadow', (
    tester,
  ) async {
    for (final density in MonoDensity.values) {
      await tester.pumpMono(inline(MonoTone.warning), around: Around(density: density));
      final mono = tester.monoAt(alert());
      final radius = density == MonoDensity.touch ? 14.0 : 12.0;
      expect(fill(tester), BoxDecoration(color: mono.color.warningSoft, borderRadius: BorderRadius.circular(radius)));
      await tester.pumpMono(
        banner(tone: MonoTone.neutral),
        around: Around(density: density),
      );
      expect(fill(tester), BoxDecoration(color: mono.color.selected, borderRadius: BorderRadius.circular(10)));
    }
  });

  testWidgets('alert/density alert/density-values alert/text-color: the size, the weight, and the color', (
    tester,
  ) async {
    for (final (density, body, small) in [(MonoDensity.touch, 16.0, 14.0), (MonoDensity.pointer, 14.0, 13.0)]) {
      await tester.pumpMono(inline(MonoTone.info), around: Around(density: density));
      final mono = tester.monoAt(alert());
      final title = style(tester, _title);
      expect((title.fontSize, title.fontWeight, title.color), (body, mono.fontWeight.strong, mono.color.fgStrong));
      expect((style(tester, _text).fontSize, style(tester, _text).color), (small, mono.color.fg2));
      await tester.pumpMono(banner(), around: Around(density: density));
      expect((style(tester, _text).fontSize, style(tester, _text).color), (body, mono.color.fg));
      final second = style(tester, 'The order stays open.');
      expect((second.fontSize, second.color), (small, mono.color.fg2));
    }
  });

  for (final density in MonoDensity.values) {
    testWidgets('alert/padding alert/gaps alert/align: the look of each part, ${density.name}', (tester) async {
      final around = Around(size: const Size(1024, 768), density: density);
      await tester.pumpMono(inline(MonoTone.danger, action: retry()), around: around);
      var area = tester.getRect(alert());
      final icon = tester.getRect(find.byType(MonoIcon));
      expect(icon.left - area.left, 16);
      expect(box(tester, _title).left - icon.right, 12);
      expect(box(tester, _title).top - area.top, 12);
      expect(area.bottom - box(tester, _text).bottom, 12);
      expect(box(tester, _text).top - box(tester, _title).bottom, 2);
      var button = lookOf(tester, find.byType(MonoButton));
      expect((button.top - area.top, area.right - button.right), (12, 16));

      const long =
          'Use a different card, or try again. The bank tells the cause in its app, and it can take some minutes. '
          'When the bank permits the payment, you do not have to do anything more in this app, because the order is open.';
      await tester.pumpMono(
        banner(text: long, action: retry(), onDismiss: () {}),
        around: around,
      );
      area = tester.getRect(alert());
      final cross = lookOf(tester, close());
      button = lookOf(tester, find.byType(MonoButton));
      expect((cross.top - area.top, area.right - cross.right), (12, 12));
      expect((button.top - area.top, cross.left - button.right), (12, 4));
      expect(button.left - box(tester, long).right, greaterThanOrEqualTo(12));
      expect(box(tester, long).height, greaterThan(30));

      await tester.pumpMono(
        banner(text: long, action: retry(), onDismiss: () {}, actionBelow: true),
        around: around,
      );
      button = lookOf(tester, find.byType(MonoButton));
      final second = box(tester, 'The order stays open.');
      expect((button.top - second.bottom, button.left), (12, second.left));
      expect(lookOf(tester, close()).left - box(tester, long).right, greaterThanOrEqualTo(12));
      expect(tester.getRect(alert()).bottom - button.bottom, 12);
    });
  }

  testWidgets(
    'alert/align: the close button is on the first line of the title, or in line with an action next to the text',
    (tester) async {
      const short = 'Your storage is full';
      const long = 'Your storage is almost full, and the shop cannot save new pictures of your products';
      MonoAlertAction action() => MonoAlertAction(label: 'Get storage', onPressed: () {});
      Future<void> check(Widget it, Around around, String title, {double? width}) async {
        await tester.pumpMono(
          SizedBox(width: width, child: it),
          around: around,
        );
        final reason = '$around $width $title';
        final area = tester.getRect(alert());
        final line = lettersOf(tester, title).first;
        final signs = find.byType(MonoIcon);
        expect(tester.getCenter(signs.first).dy, closeTo(line.center.dy, 1), reason: 'The sign: $reason');
        final cross = close().evaluate().isEmpty ? null : tester.getCenter(signs.last).dy;
        if (cross != null) expect(tester.getRect(close()).top, greaterThanOrEqualTo(area.top), reason: reason);
        if (find.text('Get storage').evaluate().isEmpty ||
            lettersOf(tester, 'Get storage').single.top > lettersOf(tester, _text).first.top) {
          if (cross != null) expect(cross, closeTo(line.center.dy, 1), reason: 'The close button: $reason');
          return;
        }
        // The box of the action has the padding of the alert, or it is at the center of a line that is higher.
        final button = lookOf(tester, find.byType(MonoButton));
        final top = button.top - area.top;
        if ((button.center.dy - line.center.dy).abs() > 1) {
          expect(top, closeTo(12, 0.01), reason: 'The action: $reason');
        }
        // With lines that are 2.5 times higher, the box is higher than its target, and it goes up by less than 1 px.
        if (around.textSize == 1) expect(top, greaterThan(11), reason: 'The action: $reason');
        // The box of the action grows with a large text and with higher lines.
        final near = around.textSize == 1 && button.height < 37 ? 0.01 : 2.5;
        if (cross != null) expect(cross, closeTo(button.center.dy, near), reason: 'In line: $reason');
      }

      for (final density in MonoDensity.values) {
        for (final direction in TextDirection.values) {
          for (final textSize in [1.0, 1.3, 2.0, 3.0]) {
            for (final size in [const Size(390, 844), const Size(1280, 800)]) {
              final around = Around(size: size, density: density, direction: direction, textSize: textSize);
              for (final title in [short, long]) {
                await check(inline(MonoTone.warning, title: title, action: action()), around, title);
                await check(banner(title: title, action: action(), onDismiss: () {}), around, title);
                await check(banner(title: title, onDismiss: () {}), around, title, width: 300);
              }
            }
          }
        }
        // Higher lines from the settings of the user.
        tester.platformDispatcher.lineHeightScaleFactorOverrideTestValue = 2.5;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final around = Around(size: const Size(1280, 800), density: density);
        await check(banner(title: short, action: action(), onDismiss: () {}), around, short);
        await check(banner(title: short, onDismiss: () {}), around, short);
        tester.platformDispatcher.clearLineHeightScaleFactorOverrideTestValue();
      }
    },
  );

  testWidgets('alert/action-space alert/long-word: nothing is cut or covered at a large text size', (tester) async {
    const address = 'https://shop.example/orders/2026/12/25/0123456789/the-payment-of-the-order';
    await tester.pumpMono(
      SingleChildScrollView(
        child: Column(
          children: [
            banner(
              text: address,
              action: MonoAlertAction(label: 'Try the payment again with a different card', onPressed: () {}),
              onDismiss: () {},
              actionBelow: false,
            ),
          ],
        ),
      ),
      around: const Around(size: Windows.narrow, textSize: 2),
      alignment: null,
    );
    final area = tester.getRect(alert());
    final action = tester.getRect(find.byType(MonoButton));
    final cross = tester.getRect(close());
    expect(action.top, greaterThanOrEqualTo(box(tester, address).bottom));
    expect(action.right, lessThanOrEqualTo(cross.left + 0.01));
    expect(area.contains(action.bottomRight), isTrue);
    expect(area.contains(cross.bottomRight), isTrue);
    expect(box(tester, address).right, lessThanOrEqualTo(cross.left));
    // The text has less than 7 times the body size next to the action.
    await tester.pumpMono(
      SizedBox(
        width: 300,
        child: inline(MonoTone.danger, action: retry(), title: 'Not sent', text: 'No'),
      ),
    );
    expect(tester.getRect(find.byType(MonoButton)).top, lessThan(box(tester, 'No').bottom));
    await tester.pumpMono(
      SizedBox(
        width: 250,
        child: inline(MonoTone.danger, action: retry(), title: 'Not sent', text: 'No'),
      ),
    );
    expect(lookOf(tester, find.byType(MonoButton)).top, greaterThan(box(tester, 'No').bottom));
  });

  testWidgets('alert/direction: the sides change, and an action below the text starts at the text', (tester) async {
    for (final below in [false, true]) {
      await tester.pumpMono(
        banner(action: retry(), onDismiss: () {}, actionBelow: below),
        around: const Around(size: Size(1024, 768), direction: TextDirection.rtl),
      );
      final area = tester.getRect(alert());
      expect(area.right - tester.getRect(find.byType(MonoIcon).first).right, 16);
      expect(lookOf(tester, close()).left - area.left, 12);
      final button = lookOf(tester, find.byType(MonoButton));
      final title = box(tester, _title);
      below ? expect(button.right, title.right) : expect(button.left - lookOf(tester, close()).right, 4);
    }
  });

  testWidgets('alert/no-focus-move alert/in-flow alert/no-cover: the content moves down, and the focus stays', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget build({required bool shows}) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (shows) banner(action: retry()),
        Focus(focusNode: node, child: const SizedBox(width: 100, height: 40)),
      ],
    );
    await tester.pumpMono(build(shows: false), alignment: Alignment.topCenter);
    node.requestFocus();
    await tester.pumpMono(build(shows: true), alignment: Alignment.topCenter);
    expect(node.hasPrimaryFocus, isTrue);
    expect(node.rect.top, tester.getRect(alert()).bottom);
    expect(tester.getSize(alert()).height, greaterThan(60));
  });

  testWidgets('alert/keyboard alert/focus alert/press: Tab, the ring, Enter, Space, and the scale', (tester) async {
    var retries = 0;
    var closes = 0;
    await tester.pumpMono(banner(action: retry(() => retries++), onDismiss: () => closes++));
    await tester.tab();
    expect(hasFocus(find.byType(MonoButton)), isTrue);
    final ring = tester.widget<FocusRing>(
      find.descendant(of: find.byType(MonoButton), matching: find.byType(FocusRing)),
    );
    expect((ring.show, ring.form), (true, FocusRingForm.outside));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(retries, 1);
    await tester.tab();
    expect(hasFocus(close()), isTrue);
    double scale(Finder button) => tester
        .widget<Transform>(find.descendant(of: button, matching: find.byType(Transform)).first)
        .transform
        .entry(0, 0);
    for (final (button, value) in [(find.byType(MonoButton), 0.97), (close(), 0.96)]) {
      final finger = await tester.startGesture(tester.getCenter(button));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 20));
      expect(scale(button), moreOrLessEquals(value, epsilon: 0.001));
      await finger.cancel();
      await tester.pumpAndSettle();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(closes, 1);
  });

  testWidgets('alert/keyboard: the text, the action, and the close button have this order in each layout', (
    tester,
  ) async {
    for (final below in [true, false]) {
      await tester.pumpMono(banner(action: retry(), onDismiss: () {}, actionBelow: below));
      final words = tester.spoken();
      final first = words.indexWhere((it) => it.startsWith('$_title\n'));
      expect(words.sublist(first), [startsWith(_title), startsWith('Try again'), startsWith('Close')]);
    }
  });

  testWidgets('alert/keyboard: a screen reader reads each alert with its buttons, and then the next alert', (
    tester,
  ) async {
    const names = ['One', 'Two', 'Three'];
    for (final it in <Widget>[
      Column(
        children: [
          for (final name in names)
            banner(
              title: name,
              action: MonoAlertAction(label: 'Solve $name', onPressed: () {}),
              onDismiss: () {},
            ),
        ],
      ),
      MonoAlertStack(
        banners: [
          for (final name in names)
            MonoAlertBanner(
              id: name,
              title: name,
              text: _text,
              action: MonoAlertAction(label: 'Solve $name', onPressed: () {}),
              dismissible: true,
            ),
        ],
      ),
    ]) {
      await tester.pumpMono(it);
      final shown = names.take(it is MonoAlertStack ? 2 : 3);
      // The first one is the announcement of the app.
      final spoken = tester.spoken().where((it) => RegExp('^(One|Two|Three)\\n|^Solve|^Close').hasMatch(it));
      expect(spoken, [
        for (final name in shown) ...[startsWith('$name\n'), startsWith('Solve $name'), startsWith('Close')],
      ]);
    }
  });

  testWidgets('alert/action alert/disabled: one small button, and a disabled one tells its cause', (tester) async {
    await tester.pumpMono(inline(MonoTone.danger, action: retry()));
    var button = tester.widget<MonoButton>(find.byType(MonoButton));
    expect((button.size, button.variant), (MonoButtonSize.sm, MonoButtonVariant.outline));
    await tester.pumpMono(
      banner(
        action: const MonoAlertAction(label: 'Try again', onPressed: null, disabledReason: 'You are offline'),
      ),
    );
    button = tester.widget<MonoButton>(find.byType(MonoButton));
    expect((button.size, button.variant), (MonoButtonSize.sm, MonoButtonVariant.secondary));
    expect(tester.semanticsOf(find.byType(MonoButton)).hint, 'You are offline');
  });

  testWidgets('alert/close alert/close-name alert/blocking alert/time: only a banner that is not blocking closes', (
    tester,
  ) async {
    var closes = 0;
    await tester.pumpMono(banner(onDismiss: () => closes++, blocking: true));
    expect(close(), findsNothing);
    await tester.pumpMono(inline(MonoTone.info));
    expect(close(), findsNothing);
    await tester.pumpMono(banner(onDismiss: () => closes++));
    await tester.pump(const Duration(minutes: 10));
    expect(find.text(_title), findsOneWidget, reason: 'It does not close after a time');
    expect(tester.semanticsOf(close()).label, 'Close');
    final button = tester.widget<MonoIconButton>(close());
    expect((button.size, button.variant), (MonoButtonSize.sm, MonoIconButtonVariant.ghost));
    await tester.tap(close());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(close(), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(closes, 1);
    expect(find.text(_title), findsNothing);
    expect(tester.getSize(alert()).height, 0);
    await tester.pumpMono(banner(onDismiss: () => closes++));
    expect(find.text(_title), findsNothing, reason: 'The same message stays closed');
    await tester.pumpMono(banner(onDismiss: () => closes++, title: 'The payment is late'));
    expect(find.text('The payment is late'), findsOneWidget);
  });

  testWidgets('alert/time: a message that comes while the banner closes shows after it', (tester) async {
    final closes = <String>[];
    Widget build(String title) => banner(title: title, tone: MonoTone.warning, onDismiss: () => closes.add(title));
    final moments = await tester.pumpMono(build('One'));
    moments.clear();
    await tester.tap(close());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpMono(build('Two'), settle: false, moments: moments);
    expect(find.text('One'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(closes, ['One']);
    expect(find.text('Two'), findsOneWidget);
    expect(moments, [moment(MonoMoment.press, 'icon-button'), moment(MonoMoment.warning, 'alert')]);
  });

  testWidgets('alert/hover: the icon of the close button gets the strong color, and not for a finger', (tester) async {
    await tester.pumpMono(banner(onDismiss: () {}));
    final color = tester.monoAt(alert()).color;
    MonoIcon cross() => tester.widget(find.descendant(of: close(), matching: find.byType(MonoIcon)));
    expect(cross().color, color.fg2);
    final mouse = await tester.hover(close());
    await tester.pumpAndSettle();
    expect(cross().color, color.fgStrong);
    final decoration =
        tester.widget<DecoratedBox>(find.descendant(of: close(), matching: find.byType(DecoratedBox)).first).decoration
            as BoxDecoration;
    expect(decoration.color, color.hoverOnFill);
    await mouse.removePointer();
    await tester.pump();
    final finger = await tester.startGesture(tester.getCenter(close()));
    await tester.pump();
    expect(cross().color, color.fg2);
    await finger.cancel();
    await tester.pumpAndSettle();
  });

  group('alert/motion:', () {
    Future<List<double>> heights(WidgetTester tester, Widget child, {bool reducedMotion = false}) async {
      await tester.pumpMono(child, settle: false, around: Around(reducedMotion: reducedMotion));
      final values = <double>[];
      for (var i = 0; i < 5; i++) {
        values.add(tester.getSize(alert()).height);
        await tester.pump(const Duration(milliseconds: 50));
      }
      return values;
    }

    double opacity(WidgetTester tester) => tester
        .widget<FadeTransition>(find.descendant(of: alert(), matching: find.byType(FadeTransition)).first)
        .opacity
        .value;

    testWidgets('a banner and a warning expand in 200 ms, and a banner goes back in the same time', (tester) async {
      for (final child in [inline(MonoTone.warning), banner(tone: MonoTone.info, onDismiss: () {})]) {
        final values = await heights(tester, KeyedSubtree(key: UniqueKey(), child: child));
        final full = tester.getSize(alert()).height;
        expect(values.first, 0);
        expect(values[1], allOf(greaterThan(0), lessThan(full / 2)));
        expect(values[2], moreOrLessEquals(full / 2, epsilon: full / 20));
        expect(values[3], allOf(greaterThan(full / 2), lessThan(full)));
        expect(values[4], full);
      }
      final full = tester.getSize(alert()).height;
      await tester.tap(close());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getSize(alert()).height, moreOrLessEquals(full / 2, epsilon: full / 20));
      await tester.pump(const Duration(milliseconds: 101));
      await tester.pump();
      expect(tester.getSize(alert()).height, 0);
      await tester.pumpAndSettle();
    });

    testWidgets('an inline danger alert fades in 150 ms with its full height', (tester) async {
      await tester.pumpMono(inline(MonoTone.danger), settle: false);
      final full = tester.getSize(alert()).height;
      expect((full > 40, opacity(tester)), (true, 0));
      await tester.pump(const Duration(milliseconds: 75));
      expect(opacity(tester), moreOrLessEquals(0.5, epsilon: 0.05));
      await tester.pump(const Duration(milliseconds: 76));
      expect(opacity(tester), 1);
      expect(tester.getSize(alert()).height, full);
    });

    testWidgets('alert/reduced-motion: only a fade, in 150 ms and out in 100 ms', (tester) async {
      final values = await heights(tester, banner(onDismiss: () {}), reducedMotion: true);
      expect(values.toSet(), hasLength(1));
      expect(opacity(tester), 1);
      await tester.tap(close());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(opacity(tester), moreOrLessEquals(0.5, epsilon: 0.05));
      expect(tester.getSize(alert()).height, values.first);
      await tester.pump(const Duration(milliseconds: 51));
      await tester.pump();
      expect(tester.getSize(alert()).height, 0);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('alert/moment: the moment of the tone at the first frame', (tester) async {
    for (final (tone, sign) in [
      (MonoTone.info, null),
      (MonoTone.neutral, null),
      (MonoTone.success, MonoMoment.success),
      (MonoTone.warning, MonoMoment.warning),
      (MonoTone.danger, MonoMoment.error),
    ]) {
      final moments = await tester.pumpMono(
        KeyedSubtree(
          key: UniqueKey(),
          child: banner(tone: tone),
        ),
        settle: false,
      );
      final expected = [if (sign != null) moment(sign, 'alert')];
      expect(moments, expected);
      await tester.pumpMono(
        banner(tone: tone, action: retry()),
        moments: moments,
      );
    }
  });

  fingerAndMouse('alert/button-moment: the action and the close button emit press', (tester, press) async {
    final moments = await tester.pumpMono(banner(tone: MonoTone.info, action: retry(), onDismiss: () {}));
    await press(find.byType(MonoButton));
    await press(close());
    expect(moments, [moment(MonoMoment.press, 'button'), moment(MonoMoment.press, 'icon-button')]);
  });

  group('alert/time: in a list that scrolls away and comes back,', () {
    final scroll = ScrollController();
    tearDownAll(scroll.dispose);
    Widget page(Widget alert) => ListView.builder(
      controller: scroll,
      itemCount: 60,
      itemBuilder: (context, index) => index == 0 ? alert : SizedBox(height: 60, child: Text('Row $index')),
    );
    Future<void> scrollAwayAndBack(WidgetTester tester) async {
      for (final offset in [2500.0, 0.0]) {
        scroll.jumpTo(offset);
        await tester.pump();
        expect(find.text('Row 1'), offset == 0 ? findsOneWidget : findsNothing);
      }
    }

    testWidgets('an open alert does not come in and does not speak a second time', (tester) async {
      for (final it in [
        inline(MonoTone.warning),
        const MonoAlertStack(
          banners: [MonoAlertBanner(id: 'a', tone: MonoTone.warning, title: _title, text: _text)],
        ),
      ]) {
        final log = listen(tester);
        final moments = await tester.pumpMono(page(it), alignment: null);
        final full = tester.getSize(alert());
        final heard = [...log];
        await scrollAwayAndBack(tester);
        expect(tester.getSize(alert()), full, reason: 'No motion');
        await tester.pump(const Duration(seconds: 3));
        expect(moments, [moment(MonoMoment.warning, 'alert')]);
        expect(log, heard);
        await tester.pumpMono(const SizedBox());
      }
    });

    testWidgets('a banner that the user closed stays closed', (tester) async {
      for (final it in [
        banner(onDismiss: () {}),
        const MonoAlertStack(
          banners: [MonoAlertBanner(id: 'a', title: _title, text: _text, dismissible: true)],
        ),
      ]) {
        await tester.pumpMono(page(it), alignment: null);
        await tester.tap(close());
        await tester.pumpAndSettle();
        expect(find.text(_title), findsNothing);
        await scrollAwayAndBack(tester);
        await tester.pumpAndSettle();
        expect(find.text(_title), findsNothing);
        await tester.pumpMono(const SizedBox());
      }
    });
  });

  testWidgets('alert/no-direct-feedback: no haptic and no sound', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(banner(onDismiss: () {}));
    await tester.tap(close());
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  testWidgets('alert/phone: the action of a banner is below the text, and the focus stays at a new width', (
    tester,
  ) async {
    bool isBelow() => lookOf(tester, find.byType(MonoButton)).top > box(tester, _text).bottom;
    for (final (size, below) in [
      (Windows.phone, true),
      (Windows.landscape, true),
      (const Size(767, 1024), true),
      (const Size(768, 1024), false),
    ]) {
      await tester.pumpMono(
        banner(action: retry()),
        around: Around(size: size),
      );
      expect(isBelow(), below, reason: '$size');
      await tester.pumpMono(
        banner(action: retry(), actionBelow: !below),
        around: Around(size: size),
      );
      expect(isBelow(), !below, reason: 'The app selects the place');
    }
    await tester.pumpMono(inline(MonoTone.danger, action: retry(), title: 'Not sent', text: _text));
    expect(isBelow(), isFalse);
    await tester.pumpMono(
      banner(action: retry()),
      around: const Around(size: Size(700, 900)),
    );
    await tester.tab();
    final focused = primaryFocus;
    await tester.pumpMono(
      banner(action: retry()),
      around: const Around(size: Size(900, 700)),
    );
    expect(primaryFocus, focused);
    expect(hasFocus(find.byType(MonoButton)), isTrue);
  });

  group('alert/focus-stays:', () {
    final presses = <String>[];
    late StateSetter change;
    late bool shows;
    late bool hasAction;

    Future<void> show(WidgetTester tester, {bool fieldAfter = false}) async {
      presses.clear();
      shows = true;
      hasAction = true;
      final text = TextEditingController();
      final node = FocusNode();
      addTearDown(text.dispose);
      addTearDown(node.dispose);
      await tester.pumpMono(
        FocusHome(
          label: 'Page',
          child: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return Column(
                children: [
                  MonoButton(onPressed: () => presses.add('before'), child: const Text('Before')),
                  if (shows)
                    banner(
                      action: hasAction ? retry(() => presses.add('action')) : null,
                      onDismiss: () => presses.add('dismiss'),
                    ),
                  if (fieldAfter)
                    TextEntry(controller: text, focusNode: node)
                  else
                    MonoButton(onPressed: () => presses.add('after'), child: const Text('After')),
                ],
              );
            },
          ),
        ),
      );
    }

    FocusNode home(WidgetTester tester) => FocusHome.maybeOf(tester.element(find.text('Before')))!;

    testWidgets('after a key, the next control, and the held key does nothing there', (tester) async {
      await show(tester);
      await tester.tab(times: 3);
      expect(hasFocus(close()), isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      for (var i = 0; i < 12; i++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(presses, ['dismiss']);
      expect(hasFocus(find.widgetWithText(MonoButton, 'After')), isTrue);
    });

    testWidgets('after a press, the part of the page, and the next Space presses nothing', (tester) async {
      for (final fieldAfter in [false, true]) {
        await show(tester, fieldAfter: fieldAfter);
        await tester.click(close());
        await tester.pumpAndSettle();
        expect(home(tester).hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(presses, ['dismiss']);
        expect(tester.testTextInput.isVisible, isFalse);
        await tester.pumpMono(const SizedBox());
      }
    });

    testWidgets('the action keeps the focus with a different tone, and with reduced motion', (tester) async {
      Widget build(MonoTone tone) => inline(tone, action: retry());
      await tester.pumpMono(build(MonoTone.info));
      await tester.tab();
      final node = primaryFocus;
      expect(hasFocus(find.byType(MonoButton)), isTrue);
      for (final (tone, reducedMotion) in [
        (MonoTone.warning, false),
        (MonoTone.danger, false),
        (MonoTone.warning, false),
        (MonoTone.warning, true),
        (MonoTone.warning, false),
      ]) {
        final height = tester.getSize(alert()).height;
        await tester.pumpMono(build(tone), around: Around(reducedMotion: reducedMotion), settle: false);
        expect(tester.getSize(alert()).height, height, reason: 'It shows already');
        await tester.pumpAndSettle();
        expect((primaryFocus, hasFocus(find.byType(MonoButton))), (node, true), reason: '$tone, $reducedMotion');
      }
    });

    testWidgets('when the app removes the alert or only its action', (tester) async {
      await show(tester);
      await tester.tab(times: 2);
      change(() => hasAction = false);
      await tester.pumpAndSettle();
      expect(primaryFocus, FocusHome.maybeOf(tester.element(find.text(_title))));
      change(() => shows = false);
      await tester.pumpAndSettle();
      expect(hasFocus(find.widgetWithText(MonoButton, 'After')), isTrue);
    });
  });

  group('a stack', () {
    MonoAlertBanner item(String id, MonoTone tone, {bool dismissible = true, MonoAlertAction? action, String? title}) =>
        MonoAlertBanner(
          id: id,
          tone: tone,
          icon: tone == MonoTone.neutral ? const MonoIcon(MonoIcons.offline) : null,
          title: title ?? id,
          text: 'Text of $id',
          action: action,
          dismissible: dismissible,
        );
    final all = [
      item('success', MonoTone.success),
      item('neutral', MonoTone.neutral),
      item('info 1', MonoTone.info),
      item('info 2', MonoTone.info),
      item('warning', MonoTone.warning),
      item('danger', MonoTone.danger, dismissible: false),
    ];
    List<String> titles(WidgetTester tester) => [for (final it in tester.widgetList<MonoAlert>(alert())) it.title];
    Finder closeOf(String title) =>
        find.descendant(of: find.widgetWithText(MonoAlert, title), matching: find.byType(MonoIconButton));
    Future<void> press(WidgetTester tester, String title) async {
      await tester.tap(closeOf(title));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'alert/stack-max alert/banner-max alert/stack-order alert/stack-close alert/stack-moment: two at most',
      (tester) async {
        final closed = <String>[];
        Widget build() => MonoAlertStack(banners: all, onDismiss: closed.add);
        final moments = await tester.pumpMono(build());
        expect(titles(tester), ['danger', 'warning']);
        expect(moments, [moment(MonoMoment.error, 'alert'), moment(MonoMoment.warning, 'alert')]);
        moments.clear();
        for (final (title, next) in [
          ('warning', 'info 1'),
          ('info 1', 'info 2'),
          ('info 2', 'neutral'),
          ('neutral', 'success'),
        ]) {
          await press(tester, title);
          expect(titles(tester), ['danger', next]);
        }
        expect(moments.last, moment(MonoMoment.success, 'alert'));
        expect(closed, ['warning', 'info 1', 'info 2', 'neutral']);
        await tester.pumpMono(build());
        expect(titles(tester), ['danger', 'success'], reason: 'A closed banner does not come back');
      },
    );

    testWidgets('alert/stack-arrival: a more important banner takes its place, and the last one waits', (tester) async {
      Widget build(List<int> places) => MonoAlertStack(banners: [for (final place in places) all[place]]);
      await tester.pumpMono(build([0, 2]));
      expect(titles(tester), ['info 1', 'success']);
      await tester.pumpMono(build([0, 2, 5]));
      expect(titles(tester), ['danger', 'info 1']);
      await tester.pumpMono(build([0, 2]));
      expect(titles(tester), ['info 1', 'success']);
    });

    testWidgets('alert/stack-role alert/stack-gap: a region with a name, and nothing with no banner', (tester) async {
      await tester.pumpMono(MonoAlertStack(banners: all));
      final node = tester.getSemantics(find.bySemanticsLabel('Messages'));
      expect(node.role, SemanticsRole.region);
      expect(tester.getTopLeft(alert().last).dy - tester.getBottomLeft(alert().first).dy, 10);
      await tester.pumpMono(const MonoAlertStack(banners: []));
      expect(tester.getSize(find.byType(MonoAlertStack)).height, 0);
      expect(find.semantics.byLabel('Messages'), findsNothing);
    });

    testWidgets('alert/stack-again alert/show-again: the message shows, and its action brings the banners back', (
      tester,
    ) async {
      var shown = 0;
      await tester.pumpMono(
        MonoAlertStack(
          banners: [all[4], all[5]],
          dismissedLabel: 'You closed all the messages.',
          onShowAgain: () => shown++,
        ),
      );
      expect(find.text('You closed all the messages.'), findsNothing);
      await press(tester, 'warning');
      expect(titles(tester), ['danger']);
      expect(find.text('You closed all the messages.'), findsOneWidget);
      await tester.click(find.text('Show all messages again'));
      await tester.pumpAndSettle();
      expect((shown, titles(tester).length), (1, 2));
      final stack = FocusHome.maybeOf(tester.element(alert().first))!;
      expect(stack.hasPrimaryFocus, isTrue, reason: 'alert/stack-focus: the stack has the focus');
    });

    testWidgets('alert/stack-close: a new message with the same id shows', (tester) async {
      await tester.pumpMono(MonoAlertStack(banners: [all[4]]));
      await press(tester, 'warning');
      expect(alert(), findsNothing);
      await tester.pumpMono(MonoAlertStack(banners: [item('warning', MonoTone.warning, title: 'A new problem')]));
      expect(find.text('A new problem'), findsOneWidget);
    });

    testWidgets('alert/time alert/stack-close: a message that comes while the banner closes shows after it', (
      tester,
    ) async {
      final closed = <String>[];
      Widget build(String title, {bool dismissible = true}) => MonoAlertStack(
        banners: [item('warning', MonoTone.warning, title: title, dismissible: dismissible)],
        onDismiss: closed.add,
        dismissedLabel: 'You closed all the messages.',
      );
      await tester.pumpMono(build('One'));
      await tester.tap(closeOf('One'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpMono(build('Two'), settle: false);
      expect(titles(tester), ['Two']);
      expect(find.text('One'), findsOneWidget, reason: 'The old message goes away first');
      await tester.pumpAndSettle();
      expect(closed, ['warning']);
      expect(find.text('Two'), findsOneWidget);
      expect(find.text('You closed all the messages.'), findsNothing);
      await press(tester, 'Two');
      expect(alert(), findsNothing);
      expect(find.text('You closed all the messages.'), findsOneWidget);
      await tester.pumpMono(build('Three'));
      await tester.tap(closeOf('Three'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpMono(build('Four', dismissible: false));
      expect(find.text('Four'), findsOneWidget);
      expect(find.text('You closed all the messages.'), findsNothing, reason: 'No message is closed now');
    });

    testWidgets('alert/icon: a tone or an icon that a banner cannot have is an error, and two banners with one id', (
      tester,
    ) async {
      MonoAlertBanner make(MonoTone tone, {bool hasIcon = false}) => MonoAlertBanner(
        id: 'a',
        tone: tone,
        icon: hasIcon ? const MonoIcon(MonoIcons.offline) : null,
        title: 'Title',
        text: 'Text',
      );
      expect(() => make(MonoTone.highlight), throwsAssertionError);
      expect(() => make(MonoTone.neutral), throwsAssertionError);
      expect(() => make(MonoTone.info, hasIcon: true), throwsAssertionError);
      expect(make(MonoTone.neutral, hasIcon: true).tone, MonoTone.neutral);
      await tester.pumpMono(MonoAlertStack(banners: [make(MonoTone.info), make(MonoTone.danger)]));
      expect('${tester.takeException()}', contains('have the same id'));
    });

    group('alert/stack-focus:', () {
      final banners = [
        item(
          'danger',
          MonoTone.danger,
          action: MonoAlertAction(label: 'Pay', onPressed: () {}),
        ),
        item(
          'warning',
          MonoTone.warning,
          action: MonoAlertAction(label: 'Free space', onPressed: () {}),
        ),
      ];
      Future<void> show(WidgetTester tester, {List<MonoAlertBanner>? items}) => tester.pumpMono(
        FocusHome(
          label: 'Page',
          child: Column(
            children: [
              MonoAlertStack(banners: items ?? banners),
              MonoButton(onPressed: () {}, child: const Text('After')),
            ],
          ),
        ),
      );

      testWidgets('after a key, the first button of the next banner, or of the previous one', (tester) async {
        await show(tester);
        await tester.tab(times: 2);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(hasFocus(find.widgetWithText(MonoButton, 'Free space')), isTrue);
        await tester.pumpMono(const SizedBox());
        await show(tester);
        await tester.tab(times: 4);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(titles(tester), ['danger']);
        expect(hasFocus(find.widgetWithText(MonoButton, 'Pay')), isTrue);
        await tester.tab();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(hasFocus(find.widgetWithText(MonoButton, 'After')), isTrue, reason: 'The stack went away');
      });

      testWidgets('after a press, and with no button, the stack', (tester) async {
        await show(tester);
        await tester.click(closeOf('danger'));
        await tester.pumpAndSettle();
        final stack = FocusHome.maybeOf(tester.element(alert()))!;
        expect(stack.hasPrimaryFocus, isTrue);
        // The stack goes away some time after the press, now with a key.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await show(tester, items: const []);
        expect(hasFocus(find.widgetWithText(MonoButton, 'After')), isTrue);
      });
    });
  });

  final samples = <String, WidgetBuilder>{
    for (final tone in _tones) 'an inline alert, ${tone.name}': (_) => inline(tone, action: retry()),
    for (final tone in [..._tones, MonoTone.neutral])
      'a banner, ${tone.name}': (_) => banner(tone: tone, action: retry(), onDismiss: () {}),
  };
  sizeTests('alert', {
    'a banner': samples['a banner, danger']!,
    'an inline alert': samples['an inline alert, danger']!,
  });
  targetTests('alert/target alert', {'a banner': samples['a banner, danger']!});
  contrastTests('alert/contrast alert', samples);
}

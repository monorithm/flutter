import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/bar_text.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/app_bar/app_bar.dart';
import 'package:monorithm_ui/src/components/avatar/avatar.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a app-bar/forced-colors: Flutter has no forced colors.

void main() {
  const longTitle = 'A long title of a screen that does not fit in the width of the bar';

  Widget action(String label) => MonoIconButton(label: label, icon: const MonoIcon(MonoIcons.search), onPressed: () {});
  Widget header({Widget? brand, Widget? child = const Text('Overview'), int end = 2}) => MonoAppBar.header(
    start: action('Toggle sidebar'),
    brand: brand,
    end: [for (var i = 0; i < end; i++) action('End $i')],
    child: child,
  );
  Widget account({String name = 'Sample shop', VoidCallback? onPressed}) => MonoAppBar.account(
    switcher: MonoAppBarSwitcher(name: name, onPressed: onPressed ?? () {}),
    end: [action('News')],
  );

  final bar = find.byType(MonoAppBar);
  Finder button(String label) => find.byWidgetPredicate((w) => w is MonoIconButton && w.label == label);
  BoxDecoration look(WidgetTester tester) =>
      tester.widget<DecoratedBox>(find.descendant(of: bar, matching: find.byType(DecoratedBox)).first).decoration
          as BoxDecoration;
  RenderParagraph text(WidgetTester tester, String data) => tester.renderObject(find.text(data));

  testWidgets('app-bar/role: the title is the main heading, and an account has no heading in the bar', (tester) async {
    await tester.pumpMono(const MonoAppBar.primary(title: 'Orders'));
    expect(tester.semanticsOf(find.text('Orders')).headingLevel, 1);
    await tester.pumpMono(const MonoAppBar.detail(title: 'Orders', headingLevel: 2));
    expect(tester.semanticsOf(find.text('Orders')).headingLevel, 2);
    await tester.pumpMono(account());
    expect(tester.semanticsOf(find.byType(MonoAppBarSwitcher)).headingLevel, 0);
  });

  testWidgets('app-bar/header app-bar/end: the header is 56 px high with a line, and its parts have their places', (
    tester,
  ) async {
    await tester.pumpMono(
      header(),
      around: const Around(size: Windows.desktop, density: MonoDensity.pointer),
    );
    final mono = tester.monoAt(find.text('Overview'));
    final box = tester.getRect(bar);
    expect(box.size, const Size(1280, 56));
    expect(look(tester).color, mono.color.bg);
    expect(look(tester).border, Border(bottom: BorderSide(color: mono.color.lineSubtle)));
    final start = tester.getRect(button('Toggle sidebar'));
    final line = tester.getRect(find.byWidgetPredicate((w) => w is ColoredBox && w.color == mono.color.line));
    expect(start.left, 12);
    expect(line.size, const Size(1, 18));
    expect(line.left - start.right, 8);
    expect(tester.getRect(find.text('Overview')).left - line.right, 8);
    expect(tester.getRect(button('End 1')).right, 1280 - 12);
    expect(tester.getRect(button('End 1')).left - tester.getRect(button('End 0')).right, 8);
  });

  testWidgets('app-bar/primary: 52 px with no line, and the title at the start', (tester) async {
    await tester.pumpMono(MonoAppBar.primary(title: 'Orders', end: [action('Search'), action('Filter')]));
    final mono = tester.monoAt(find.text('Orders'));
    expect(tester.getSize(bar), const Size(390, 52));
    expect(look(tester).border, isNull);
    expect(tester.getRect(find.text('Orders')).left, 16);
    expect(tester.getRect(button('Filter')).right, 390 - 6);
    final style = text(tester, 'Orders').text.style!;
    expect(style.fontSize, mono.fontSize.title2);
    expect(style.fontWeight, mono.fontWeight.strong);
    expect(style.color, mono.color.fgStrong);
  });

  testWidgets('app-bar/detail: 52 px with a line, Back at the start, and the title at the center', (tester) async {
    await tester.pumpMono(MonoAppBar.detail(title: 'Order 1047', end: [action('More')]));
    final mono = tester.monoAt(find.text('Order 1047'));
    expect(tester.getSize(bar), const Size(390, 52));
    expect(look(tester).border, Border(bottom: BorderSide(color: mono.color.lineSubtle)));
    expect(tester.getRect(button('Back')).left, 4);
    // The start has a padding of 4 px, and the end has 6 px.
    expect(tester.getCenter(find.text('Order 1047')).dx, closeTo(195 - 1, 0.5));
    expect(text(tester, 'Order 1047').text.style!.fontSize, mono.fontSize.title3);
    await tester.pumpMono(
      MonoAppBar.detail(title: 'A title of the order', end: [action('A'), action('B'), action('C')]),
    );
    final title = tester.getRect(find.text('A title of the order'));
    expect(title.right, lessThanOrEqualTo(tester.getRect(button('A')).left - 2));
  });

  testWidgets('app-bar/back: Back tells its place, mirrors, and goes to the page before', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(const Text('first'), navigatorKey: navigator);
    navigator.currentState!.push(
      PageRouteBuilder<void>(
        pageBuilder: (context, _, _) => const MonoAppBar.detail(title: 'Order', backTo: 'Orders'),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.semanticsOf(button('Back to Orders')).label, 'Back to Orders');
    expect(MonoIcons.back.mirror || MonoIcons.back.rtlOps != null, isTrue);
    await tester.tap(button('Back to Orders'));
    await tester.pumpAndSettle();
    expect(find.text('first'), findsOneWidget);
    var presses = 0;
    await tester.pumpMono(MonoAppBar.detail(title: 'Order', onBack: () => presses++));
    await tester.tap(button('Back'));
    await tester.pumpAndSettle();
    expect(presses, 1);
  });

  testWidgets('app-bar/long-title: a long name ends with an ellipsis, and it covers no action', (tester) async {
    const around = Around(size: Windows.narrow);
    for (final (widget, name) in [
      (MonoAppBar.primary(title: longTitle, end: [action('A'), action('B')]), longTitle),
      (MonoAppBar.detail(title: longTitle, end: [action('A'), action('B')]), longTitle),
      (
        MonoAppBar.account(
          switcher: MonoAppBarSwitcher(name: longTitle, onPressed: () {}),
          end: [action('A')],
        ),
        longTitle,
      ),
      (header(brand: const Text(longTitle), end: 1), longTitle),
    ]) {
      await tester.pumpMono(widget, around: around);
      expect(tester.takeException(), isNull);
      expect(text(tester, name).didExceedMaxLines || text(tester, name).size.width < 300, isTrue);
      expect(text(tester, name).size.height, lessThan(40), reason: 'One line');
      final first = button('A').evaluate().isEmpty ? button('End 0') : button('A');
      expect(tester.getRect(find.text(name)).right, lessThanOrEqualTo(tester.getRect(first).left));
      expect(tester.spoken().where((text) => text.contains(longTitle)), hasLength(1), reason: 'The full text');
    }
    final content = tester.getRect(find.text('Overview')), end = tester.getRect(button('End 0'));
    expect(end.left - 8 - content.left, greaterThanOrEqualTo((320 - 24) / 4 - 0.01));
  });

  testWidgets('app-bar/text-size text/user-size: a title takes 60 % of the change, each text stops at 130 %, and the '
      'height does not change', (tester) async {
    late TextScaler inPopup;
    for (final (widget, height, size, larger) in [
      (const MonoAppBar.primary(title: 'Gy Orders'), 52.0, 22.0, 22 * 1.12),
      // A title is never smaller than the body text.
      (const MonoAppBar.detail(title: 'Gy Orders'), 52.0, 17.0, 16 * 1.2),
      (account(name: 'Gy Orders'), 52.0, 16.0, 16 * 1.2),
      (header(brand: const Text('Gy Orders'), end: 0), 56.0, 16.0, 16 * 1.2),
    ]) {
      for (final (textSize, shown) in [(1.0, size), (1.2, larger), (2.0, size * 1.3), (3.1, size * 1.3)]) {
        await tester.pumpMono(widget, around: Around(textSize: textSize));
        expect(tester.getSize(bar).height, height);
        final title = text(tester, 'Gy Orders');
        expect(title.textScaler.scale(title.text.style!.fontSize!), closeTo(shown, 0.001), reason: '$textSize');
        final box = tester.getRect(bar), place = tester.getRect(find.text('Gy Orders'));
        expect(place.top, greaterThanOrEqualTo(box.top));
        expect(place.bottom, lessThanOrEqualTo(box.bottom));
      }
    }
    await tester.pumpMono(
      header(
        child: BarText.none(
          child: Builder(
            builder: (context) {
              inPopup = MediaQuery.textScalerOf(context);
              return const SizedBox();
            },
          ),
        ),
      ),
      around: const Around(textSize: 2),
    );
    expect(inPopup.scale(10), 20, reason: 'A surface of the bar has the full text size');
  });

  testWidgets('app-bar/target: on a phone, the icon of Back is 24 px in a target of 44 px', (tester) async {
    await tester.pumpMono(MonoAppBar.detail(title: 'Order', end: [action('More')]));
    for (final name in ['Back', 'More']) {
      final size = tester.getSize(button(name));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
    }
    final icon = find.descendant(of: button('Back'), matching: find.byType(MonoIcon));
    expect(tester.getSize(icon), const Size(24, 24));
    expect(IconSize.maybeOf(tester.element(button('More'))), 24);
  });

  testWidgets('app-bar/safe-area: the safe area adds to the height, and the fill is behind the status bar', (
    tester,
  ) async {
    await tester.pumpMono(
      const MonoAppBar.detail(title: 'Order'),
      alignment: Alignment.topCenter,
      around: const Around(padding: EdgeInsets.only(top: 59, left: 30)),
    );
    expect(tester.getRect(bar), const Rect.fromLTRB(0, 0, 390, 59 + 52));
    final fill = find.descendant(of: bar, matching: find.byType(DecoratedBox)).first;
    expect(tester.getRect(fill), tester.getRect(bar));
    expect(tester.getRect(button('Back')).top, greaterThanOrEqualTo(59));
    expect(tester.getRect(button('Back')).left, 34);
    for (final theme in Brightness.values) {
      await tester.pumpMono(
        const MonoAppBar.detail(title: 'Order'),
        around: Around(brightness: theme),
      );
      final style = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(find.byType(AnnotatedRegion<SystemUiOverlayStyle>))
          .value;
      expect(style.statusBarBrightness, theme);
      expect(style.statusBarIconBrightness, isNot(theme));
    }
  });

  testWidgets('app-bar/direction: the bar mirrors, and a title keeps the direction of its script', (tester) async {
    const rtl = Around(size: Windows.narrow, direction: TextDirection.rtl);
    await tester.pumpMono(
      MonoAppBar.detail(title: longTitle, end: [action('More')]),
      around: rtl,
    );
    expect(tester.getRect(button('Back')).right, 320 - 4);
    expect(tester.getRect(button('More')).left, 6);
    expect(text(tester, longTitle).textDirection, TextDirection.ltr);
    await tester.pumpMono(
      MonoAppBar.primary(title: 'Orders', end: [action('More')]),
      around: rtl,
    );
    expect(tester.getRect(find.text('Orders')).right, 320 - 16);
    await tester.pumpMono(header(end: 1), around: rtl);
    expect(tester.getRect(button('Toggle sidebar')).right, 320 - 12);
    expect(tester.getRect(button('End 0')).left, 12);
  });

  testWidgets('app-bar/switcher: one button with the avatar, the name, and the chevron', (tester) async {
    await tester.pumpMono(account());
    expect(tester.getSize(bar), const Size(390, 52));
    expect(look(tester).border, isNull);
    final part = find.byType(MonoAppBarSwitcher);
    expect(
      tester.getSemantics(find.descendant(of: part, matching: find.byType(Pressable))),
      isSemantics(label: 'Switch account, current account Sample shop', isButton: true, hasTapAction: true),
    );
    final avatar = tester.getRect(find.byType(MonoAvatar)), name = tester.getRect(find.text('Sample shop'));
    final chevron = tester.getRect(find.byWidgetPredicate((w) => w is MonoIcon && w.icon == MonoIcons.chevron));
    expect(avatar.size, const Size(32, 32));
    expect(avatar.left, 16);
    expect(name.left - avatar.right, 10);
    expect(chevron.left - name.right, 10);
    expect(chevron.size, const Size(16, 16));
    final mono = tester.monoAt(part);
    Color? fill() =>
        (tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: find.descendant(of: part, matching: find.byType(SmoothBox)),
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration)
            .color;
    await tester.hover(part);
    await tester.pumpAndSettle();
    expect(fill(), mono.color.hover);
    final box = tester.getRect(find.descendant(of: part, matching: find.byType(SmoothBox)));
    expect(box.left, 16 - 6);
    final finger = await tester.startGesture(tester.getCenter(part));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(fill(), mono.color.pressed);
    await finger.up();
    await tester.pumpAndSettle();
  });

  fingerAndMouse('app-bar/moment app-bar/no-direct-feedback: only the switcher emits a moment of the bar', (
    tester,
    press,
  ) async {
    var presses = 0;
    final moments = await tester.pumpMono(account(onPressed: () => presses++));
    await press(find.byType(MonoAppBarSwitcher));
    expect(presses, 1);
    expect(moments, [moment(MonoMoment.press, 'app-bar')]);
    await tester.pumpAndSettle();
    await tester.pumpMono(
      MonoAppBar.detail(title: 'Order', onBack: () {}),
      moments: moments..clear(),
    );
    await press(button('Back'));
    await press(find.text('Order'));
    expect(moments, [moment(MonoMoment.press, 'icon-button')]);
    await tester.pumpAndSettle();
  });

  testWidgets('a key shows the ring of the switcher', (tester) async {
    await tester.pumpMono(account());
    await tester.tab();
    final ring = find.descendant(of: find.byType(MonoAppBarSwitcher), matching: find.byType(FocusRing)).first;
    expect(tester.widget<FocusRing>(ring).show, isTrue);
  });

  testWidgets('Android reads the title as the name of a new page', (tester) async {
    await tester.pumpMono(const MonoAppBar.primary(title: 'Orders'));
    expect(
      tester.semanticsOf(find.text('Orders')).flagsCollection.namesRoute,
      defaultTargetPlatform != TargetPlatform.iOS && defaultTargetPlatform != TargetPlatform.macOS,
    );
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

  final samples = <String, WidgetBuilder>{
    'header': (context) => header(brand: const Text('Sample shop with a long name'), end: 1),
    'primary': (context) => MonoAppBar.primary(title: longTitle, end: [action('A'), action('B')]),
    'detail': (context) => MonoAppBar.detail(title: longTitle, backTo: 'Orders', end: [action('A')]),
    'account': (context) => account(name: 'Sample shop with a very long name of the account'),
  };
  sizeTests('app-bar', samples);
  targetTests('app-bar', samples);
  contrastTests('app-bar', samples);

  testWidgets('app-bar/long-title app-bar/text-size: a text next to the mark stays on one line', (tester) async {
    await tester.pumpMono(
      const MonoAppBar.header(
        brand: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(dimension: 24),
            Flexible(child: Text('A sample shop with a very long name')),
          ],
        ),
        child: Text('Overview of all the orders of the last month'),
      ),
      around: const Around(size: Windows.narrow, textSize: 2),
    );
    expect(tester.takeException(), isNull);
    for (final text in ['A sample shop with a very long name', 'Overview of all the orders of the last month']) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
      expect(paragraph.maxLines, 1);
      expect(paragraph.overflow, TextOverflow.ellipsis);
    }
  });

  testWidgets('app-bar/safe-area: a screen that covers the page has Close at the start and one action at the end', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(const Text('page'), navigatorKey: navigator);
    for (final direction in TextDirection.values) {
      navigator.currentState!.push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Directionality(
            textDirection: direction,
            child: Align(
              alignment: Alignment.topCenter,
              child: MonoAppBar.cover(end: [action('Help')]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final bar = tester.getRect(find.byType(MonoAppBar));
      final close = tester.getCenter(find.byType(MonoIconButton).first),
          help = tester.getCenter(find.byType(MonoIconButton).last);
      expect(bar.height, 52);
      expect(close.dx < help.dx, direction == TextDirection.ltr);
      expect(tester.semanticsOf(find.byType(MonoIconButton).first).label, 'Close');
      await tester.tap(find.byType(MonoIconButton).first);
      await tester.pumpAndSettle();
      expect(find.byType(MonoAppBar), findsNothing);
    }
    var closed = 0;
    await tester.pumpMono(MonoAppBar.cover(title: 'Sign in', onClose: () => closed++));
    expect(tester.getCenter(find.text('Sign in')).dx, moreOrLessEquals(195, epsilon: 1));
    await tester.tap(find.byType(MonoIconButton));
    expect(closed, 1);
  });
}

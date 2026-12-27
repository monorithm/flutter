import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/screens/comments.dart';
import 'package:monorithm_gallery/screens/dashboard.dart';
import 'package:monorithm_gallery/screens/edit_product.dart';
import 'package:monorithm_gallery/screens/product.dart';
import 'package:monorithm_gallery/screens/product_photo.dart';
import 'package:monorithm_gallery/screens/seller_dashboard.dart';
import 'package:monorithm_gallery/screens/shop.dart';
import 'package:monorithm_gallery/screens/sign_in.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

const _phone = Size(390, 844);
const _turned = Size(844, 390);
const _desktop = Size(1280, 800);

/// An order that waits for the sign-in.
final _order = Amounts([OrderLine(Shop().products.first, size: 'Medium')]);

Widget _product() => switch (Shop()) {
  final shop => ProductScreen(shop, shop.products.first, backTo: 'Discover'),
};

Widget _edit() => switch (Shop()) {
  final shop => EditProductScreen(shop, product: shop.products.first),
};

/// The text of an amount in cents, with or without the cents.
String _price(int cents, {bool isRound = false}) {
  final digits = isRound ? '${(cents / 100).round()}' : (cents / 100).toStringAsFixed(2);
  return '\u20ac${digits.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(\.|$))'), (match) => '${match[1]},')}';
}

/// Changes the window. The app stays.
Future<void> _resize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  await tester.pumpAndSettle();
}

Future<void> _start(WidgetTester tester, Widget home, {Size size = _phone, double text = 1}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MonoApp(
      key: UniqueKey(),
      debugShowCheckedModeBanner: false,
      density: size.width < 1024 ? MonoDensity.touch : MonoDensity.pointer,
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _controlK(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

/// The input that has the focus.
EditableText? _focused() => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>();

/// The scroll position of the page.
ScrollPosition _page(WidgetTester tester) => tester
    .state<ScrollableState>(find.descendant(of: find.byType(MonoPageBody), matching: find.byType(Scrollable)).first)
    .position;

/// The texts that show only a part, and the texts with a break in a word.
({List<String> cut, List<String> broken}) _texts(WidgetTester tester) {
  final cut = <String>[], broken = <String>[];
  for (final paragraph in tester.allRenderObjects.whereType<RenderParagraph>().toSet()) {
    if (!paragraph.hasSize || paragraph.size.isEmpty) continue;
    final text = paragraph.text.toPlainText();
    if (paragraph.didExceedMaxLines || paragraph.textSize.height > paragraph.size.height + 1) cut.add(text);
    if (paragraph.softWrap && paragraph.getMinIntrinsicWidth(double.infinity) > paragraph.size.width + 1) {
      broken.add(text);
    }
  }
  return (cut: cut, broken: broken);
}

/// True for a part of a row that scrolls to the side.
bool _sideRow(RenderObject part) {
  for (RenderObject? place = part; place != null; place = place.parent) {
    if (place case RenderViewportBase(axis: Axis.horizontal)) return true;
  }
  return false;
}

void main() {
  setUpAll(() async {
    for (final (family, file) in [('Inter', 'Inter.ttf'), ('JetBrains Mono', 'JetBrainsMono.ttf')]) {
      final bytes = File('../lib/fonts/$file').readAsBytes();
      await (FontLoader(family)..addFont(bytes.then(ByteData.sublistView))).load();
    }
  });

  testWidgets('seller: the search finds an order, and Back closes one surface at a time', (tester) async {
    await _start(tester, SellerDashboardScreen(Shop()), size: _desktop);
    await _controlK(tester);
    await tester.enterText(find.byType(EditableText), 'alex');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('SK-1048'), findsOneWidget);
    expect(find.text('Open orders'), findsNothing);
    // The header shows above the page of the order, thus its search also opens there.
    await _controlK(tester);
    expect(find.byType(EditableText), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsNothing);
    expect(find.text('SK-1048'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Open orders'), findsOneWidget);
    await _controlK(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsNothing);
    expect(find.text('Open orders'), findsOneWidget);
  });

  testWidgets('seller: on a phone, the page of an order covers the search', (tester) async {
    await _start(tester, SellerDashboardScreen(Shop()));
    await _controlK(tester);
    await tester.enterText(find.byType(EditableText), 'alex');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('SK-1048'), findsOneWidget);
    await _controlK(tester);
    expect(find.byType(EditableText), findsNothing);
  });

  testWidgets('seller: a command changes the period', (tester) async {
    await _start(tester, SellerDashboardScreen(Shop()), size: _desktop);
    await _controlK(tester);
    await tester.enterText(find.byType(EditableText), 'last 7 days');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.textContaining(_price(Shop().numbers(7).sales, isRound: true)), findsWidgets);
  });

  testWidgets('seller: a different width keeps the query, the period, and the scroll position', (tester) async {
    await _start(tester, SellerDashboardScreen(Shop()), size: _desktop);
    await tester.tap(find.bySemanticsLabel('7d'));
    await tester.pumpAndSettle();
    final scroll = _page(tester);
    scroll.jumpTo(200);
    await _controlK(tester);
    await tester.enterText(find.byType(EditableText), 'alex');
    // A window that is higher than the rest of the page moves the page, thus each window here is low.
    for (final size in [_phone, _desktop, const Size(820, 800), _desktop]) {
      await _resize(tester, size);
      expect(tester.takeException(), isNull, reason: '$size');
      expect(_focused()?.controller.text, 'alex', reason: '$size');
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.textContaining(_price(Shop().numbers(7).sales, isRound: true)), findsWidgets);
    expect(_page(tester).pixels, 200);
  });

  testWidgets('dashboard: a notification opens its order, and Back closes one surface at a time', (tester) async {
    await _start(tester, DashboardScreen(Shop()));
    final bell = find.bySemanticsLabel(RegExp('^Notifications'));
    await tester.tap(bell);
    await tester.pumpAndSettle();
    expect(find.text('New order of Alex Kim'), findsOneWidget);
    for (final size in [_turned, const Size(820, 1180), _phone]) {
      await _resize(tester, size);
      expect(tester.takeException(), isNull, reason: '$size');
      expect(find.text('New order of Alex Kim'), findsOneWidget, reason: '$size');
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('New order of Alex Kim'), findsNothing);
    expect(find.text('Overview'), findsWidgets);
    await tester.tap(bell);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New order of Alex Kim'));
    await tester.pumpAndSettle();
    expect(find.text('SK-1048'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Overview'), findsWidgets);
  });

  testWidgets('sign-in: a turn of the phone keeps the number and the focus', (tester) async {
    await _start(tester, SignInScreen(order: _order));
    await tester.tap(find.byType(EditableText).first);
    await tester.pump();
    await tester.enterText(find.byType(EditableText).first, '501');
    await tester.pumpAndSettle();
    final text = _focused()!.controller.text;
    for (final size in [_turned, _phone]) {
      await _resize(tester, size);
      expect(tester.takeException(), isNull);
      expect(_focused()?.controller.text, text);
    }
  });

  testWidgets('comments: the video continues while the comments are open', (tester) async {
    double position() => tester
        .widget<Transform>(
          find
              .ancestor(
                of: find.byWidgetPredicate((widget) => widget is Image && widget.image is PhotoImage),
                matching: find.byType(Transform),
              )
              .first,
        )
        .transform
        .getMaxScaleOnAxis();
    for (final size in [_phone, _desktop]) {
      await _start(tester, CommentsScreen(Shop()), size: size);
      await tester.tap(find.bySemanticsLabel(RegExp('^Comments, ')));
      await tester.pumpAndSettle();
      final before = position();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(position(), greaterThan(before), reason: '$size');
      expect(find.textContaining('The straw looks beautiful'), findsOneWidget);
    }
  });

  testWidgets('edit: a turn keeps the text, the focus, and the scroll position', (tester) async {
    await _start(tester, _edit());
    await tester.enterText(find.byType(EditableText).first, 'A new name');
    await tester.pumpAndSettle();
    for (final size in [_turned, _phone, _desktop, _phone]) {
      await _resize(tester, size);
      expect(tester.takeException(), isNull, reason: '$size');
      expect(_focused()?.controller.text, 'A new name', reason: '$size');
    }
    final scroll = Scrollable.of(tester.element(find.byType(MonoSwitch))).position;
    scroll.jumpTo(scroll.maxScrollExtent / 2);
    await tester.pumpAndSettle();
    final place = scroll.pixels;
    expect(place, greaterThan(0));
    // The form is higher than this window.
    await _resize(tester, const Size(1280, 500));
    await _resize(tester, _phone);
    expect(Scrollable.of(tester.element(find.byType(MonoSwitch))).position.pixels, closeTo(place, 1));
    expect(find.text('A new name'), findsOneWidget);
  });

  testWidgets('comments: a turn of the phone keeps the sheet, the text, and the focus', (tester) async {
    await _start(tester, CommentsScreen(Shop()));
    await tester.tap(find.bySemanticsLabel(RegExp('^Comments, ')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Beautiful');
    for (final size in [_turned, _phone, _desktop, _phone]) {
      await _resize(tester, size);
      expect(tester.takeException(), isNull, reason: '$size');
      expect(find.textContaining('The straw looks beautiful'), findsOneWidget, reason: '$size');
      expect(_focused()?.controller.text, 'Beautiful', reason: '$size');
    }
  });

  testWidgets('product: a turn keeps the options, and Back closes the top sheet first', (tester) async {
    await _start(tester, _product());
    await tester.tap(find.text('Choose the options'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('^Increase')));
    await tester.pumpAndSettle();
    for (final size in [_turned, _phone]) {
      await _resize(tester, size);
      expect(tester.takeException(), isNull, reason: '$size');
      expect(find.textContaining('Buy now \u00b7 \u20ac100.90'), findsOneWidget, reason: '$size');
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.textContaining('Buy now \u00b7 \u20ac100.90'), findsNothing);
    expect(find.text('Choose the options'), findsOneWidget);
  });

  for (final (name, screen) in <(String, Widget Function())>[
    ('sign-in', () => SignInScreen(order: _order)),
    ('dashboard', () => DashboardScreen(Shop())),
    ('product', () => _product()),
    ('comments', () => CommentsScreen(Shop())),
    ('edit', () => _edit()),
    ('seller', () => SellerDashboardScreen(Shop())),
  ]) {
    testWidgets('$name: no text is cut at 320 px and 200 %', (tester) async {
      await _start(tester, screen(), size: const Size(320, 640), text: 2);
      expect(tester.takeException(), isNull);
      final (:cut, :broken) = _texts(tester);
      expect(cut, isEmpty, reason: 'The user sees only a part');
      expect(broken, isEmpty, reason: 'A break in a word');
    });

    testWidgets('$name: a phone in landscape keeps each text out of its cutout', (tester) async {
      tester.view.padding = const FakeViewPadding(left: 62, right: 62, bottom: 21);
      tester.view.viewPadding = const FakeViewPadding(left: 62, right: 62, bottom: 21);
      await _start(tester, screen(), size: const Size(852, 393));
      expect(tester.takeException(), isNull);
      final below = <String>[];
      for (final paragraph in tester.allRenderObjects.whereType<RenderParagraph>().toSet()) {
        if (!paragraph.hasSize || paragraph.size.isEmpty) continue;
        final place = MatrixUtils.transformRect(paragraph.getTransformTo(null), Offset.zero & paragraph.size);
        // A row that scrolls to the side goes to the edge of the window.
        final isInRow = _sideRow(paragraph);
        if (!isInRow && (place.left < 62 - 0.1 || place.right > 852 - 62 + 0.1)) {
          below.add('${paragraph.text.toPlainText()} $place');
        }
      }
      expect(below, isEmpty);
    });
  }
}

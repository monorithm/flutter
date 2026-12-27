import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';
import 'package:monorithm_gallery/screens/cart.dart';
import 'package:monorithm_gallery/screens/comments.dart';
import 'package:monorithm_gallery/screens/dashboard.dart';
import 'package:monorithm_gallery/screens/edit_product.dart';
import 'package:monorithm_gallery/screens/product.dart';
import 'package:monorithm_gallery/screens/seller_dashboard.dart';
import 'package:monorithm_gallery/screens/shop.dart';
import 'package:monorithm_gallery/screens/sign_in.dart';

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

final _all = GlobalKey();
const _phone = Size(390, 844);

void main() {
  setUpAll(() async {
    Future<void> load(String family, List<String> files) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(File('../lib/fonts/$file').readAsBytes().then(ByteData.sublistView));
      }
      return loader.load();
    }

    await load('Inter', ['Inter.ttf', 'Inter-Italic.ttf']);
    await load('JetBrains Mono', ['JetBrainsMono.ttf', 'JetBrainsMono-Italic.ttf']);
  });

  Future<void> start(
    WidgetTester tester,
    Widget home, {
    Size size = _phone,
    Brightness brightness = Brightness.dark,
    double text = 1,
    TextDirection direction = TextDirection.ltr,
  }) async {
    final safe = size.width < 1024 ? const FakeViewPadding(top: 47, bottom: 34) : FakeViewPadding.zero;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size
      ..padding = safe
      ..viewPadding = safe;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _all,
        child: MonoApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          brightness: brightness,
          density: size.width < 1024 ? MonoDensity.touch : MonoDensity.pointer,
          builder: (context, child) => Directionality(textDirection: direction, child: child!),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> picture(WidgetTester tester, String name) async {
    if (!const bool.fromEnvironment('PICTURES')) return;
    await tester.runAsync(() async {
      final image = await tester.renderObject<RenderRepaintBoundary>(find.byKey(_all)).toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('build/pictures/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
    });
  }

  testWidgets('sign-in: the number, then the code', (tester) async {
    await start(tester, const SizedBox());
    final result = tester
        .state<NavigatorState>(find.byType(Navigator).last)
        .push<bool>(MonoPageRoute(builder: (_) => SignInScreen(order: _order)));
    bool? done;
    result.then((value) => done = value).ignore();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '030 1234567');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send code'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Sending the code'), findsWidgets);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Enter the code'), findsOneWidget);
    await picture(tester, 'screen-code');
    await tester.enterText(find.byType(EditableText), '111111');
    await tester.pumpAndSettle();
    expect(find.textContaining('This code is not correct.'), findsOneWidget);
    expect(done, isNull);
    await tester.enterText(find.byType(EditableText), '123456');
    await tester.pumpAndSettle();
    expect(done, isTrue);
    expect(find.byType(SignInScreen), findsNothing);
  });

  testWidgets('sign-in: the help, the terms, and the policy open', (tester) async {
    await start(tester, const SignInScreen());
    for (final (name, text) in [
      ('Help', 'some seconds'),
      ('Terms', 'terms of this demo'),
      ('Privacy Policy', 'keeps no data'),
    ]) {
      if (name == 'Help') {
        await tester.tap(find.text(name));
      } else {
        tester.semantics.tap(find.semantics.byLabel(name));
      }
      await tester.pumpAndSettle();
      expect(find.textContaining(text, findRichText: true), findsWidgets, reason: name);
      await tester.tap(find.bySemanticsLabel('Close').last);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('dashboard: the switch of the shop has a way back to the gallery', (tester) async {
    await start(tester, const SizedBox());
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last)
      ..push(MonoPageRoute<void>(builder: (_) => DashboardScreen(Shop())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sample shop').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave the demo'));
    await tester.pumpAndSettle();
    expect(find.byType(DashboardScreen), findsNothing);
    expect(navigator.canPop(), isFalse);
  });

  testWidgets('dashboard: a period changes the numbers', (tester) async {
    final shop = Shop();
    await start(tester, DashboardScreen(shop));
    for (final days in [30, 7, 90]) {
      await tester.tap(find.bySemanticsLabel('${days}d'));
      await tester.pumpAndSettle();
      expect(find.textContaining(_price(shop.numbers(days).sales, isRound: true)), findsWidgets);
      expect(find.textContaining('${shop.numbers(days).orders}'), findsWidgets);
    }
  });

  testWidgets('dashboard: the next step of an order changes its state, and Undo gives the old one', (tester) async {
    final shop = Shop();
    final order = shop.openOrders.first, before = shop.openOrders.length;
    await start(tester, DashboardScreen(shop));
    await tester.scrollUntilVisible(find.text(order.customer), 100, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(order.customer));
    await tester.pumpAndSettle();
    expect(find.text(order.id), findsOneWidget);
    expect(find.textContaining(_price(order.amounts.total)), findsWidgets);
    await picture(tester, 'screen-order');
    await tester.tap(find.text('Mark as sent'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(order.state, OrderState.sent);
    expect(shop.openOrders.length, before - 1);
    expect(find.text('${order.id} is sent'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(shop.openOrders.first, order);
    expect(find.text(order.customer), findsOneWidget);
  });

  testWidgets('dashboard: the user buys a product, signs in one time, and the order is in the list', (tester) async {
    final shop = Shop();
    await start(tester, DashboardScreen(shop));
    await tester.tap(find.bySemanticsLabel(RegExp('Discover')).last);
    await tester.pumpAndSettle();
    await picture(tester, 'screen-discover');
    await tester.tap(find.text('Woven tote bag'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose the options'));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-options');
    expect(find.textContaining('Buy now \u00b7 \u20ac52.90'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^Increase')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delivery to Berlin'));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-delivery');
    await tester.tap(find.text('Pickup at the shop'));
    await tester.pumpAndSettle();
    expect(find.text('Pickup at the shop'), findsOneWidget);
    expect(find.text('Delivery to Berlin'), findsNothing);
    await tester.tap(find.textContaining('Buy now \u00b7 \u20ac96.00'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to place your order'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '030 1234567');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send code'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '123456');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await picture(tester, 'screen-bought');
    // The user is again on the page of the product.
    expect(find.text('Order SK-1049 is placed'), findsOneWidget);
    expect(find.text('Choose the options').hitTestable(), findsOneWidget);
    expect(shop.orders.first.customer, userName);
    expect(shop.orders.first.amounts.total, 9600);
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Back to Discover'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Orders').last);
    await tester.pumpAndSettle();
    expect(find.text(userName), findsOneWidget);
  });

  testWidgets('cart: a discount code, a delivery, and a product that goes away change the total', (tester) async {
    final shop = Shop()..isSignedIn = true;
    shop.cart.addAll([OrderLine(shop.products[0], size: 'Large', count: 2), OrderLine(shop.products[1])]);
    await start(tester, DashboardScreen(shop));
    await tester.tap(find.bySemanticsLabel(RegExp('Discover')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CartButton));
    await tester.pumpAndSettle();
    // 2 x 48 + 18 + 4.90
    expect(find.textContaining('Buy now \u00b7 \u20ac118.90'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'straw10');
    await tester.pumpAndSettle();
    await picture(tester, 'screen-cart');
    // 114 - 11.40 + 4.90
    expect(find.textContaining('Buy now \u00b7 \u20ac107.50'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Remove Stoneware cup'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Buy now \u00b7 \u20ac91.30'), findsOneWidget);
    await tester.tap(find.textContaining('Buy now'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Order SK-1049 is placed'), findsOneWidget);
    expect(shop.cart, isEmpty);
    await tester.tap(find.byType(CartButton));
    await tester.pumpAndSettle();
    expect(find.text('Your cart is empty'), findsOneWidget);
    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('dashboard: Create makes a product and a discount code', (tester) async {
    final shop = Shop();
    Future<void> create(String kind, String button) async {
      await tester.tap(find.bySemanticsLabel('Create').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(kind));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).first, kind == 'Product' ? 'Straw hat' : 'sun20');
      if (kind == 'Product') {
        await tester.enterText(find.byType(EditableText).at(2), '35');
        // With no photo, the button asks for one. Then it continues.
        Future<void> show() async {
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

        await tester.tap(find.text(button));
        await show();
        await tester.tap(find.bySemanticsLabel('Close').last);
        await tester.pumpAndSettle();
        expect(shop.products, hasLength(8));
        await tester.tap(find.text(button));
        await show();
        await tester.tap(find.bySemanticsLabel('Photo of the basket').last);
        await tester.pump(const Duration(milliseconds: 300));
      }
      if (kind != 'Product') await tester.pumpAndSettle();
      await picture(tester, 'screen-new-${kind.toLowerCase().replaceAll(' ', '-')}');
      if (kind != 'Product') await tester.tap(find.text(button));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 20));
      await tester.pumpAndSettle();
    }

    await start(tester, DashboardScreen(shop));
    await create('Product', 'Add to the shop');
    expect(shop.products.first.name, 'Straw hat');
    expect(shop.products.first.price, 3500);
    await create('Discount code', 'Create the code');
    expect(shop.codes['SUN20'], 10);
  });

  testWidgets('dashboard: in a wide window, an order opens next to the navigation', (tester) async {
    await start(tester, DashboardScreen(Shop()), size: const Size(1280, 800));
    await tester.tap(find.text('Alex Kim'));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-order-wide');
    expect(find.text('Mark as sent').hitTestable(), findsOneWidget);
    expect(find.text('Explore').hitTestable(), findsOneWidget);
    await tester.tap(find.text('My page'));
    await tester.pumpAndSettle();
    expect(find.text('Open orders').hitTestable(), findsOneWidget);
  });

  testWidgets('dashboard: the photo of a card moves to the page of the product', (tester) async {
    double width() => tester
        .widgetList<RawImage>(find.byType(RawImage))
        .indexed
        .map((image) => tester.getSize(find.byType(RawImage).at(image.$1)).width)
        .reduce(math.max);
    await start(tester, DashboardScreen(Shop()));
    await tester.tap(find.bySemanticsLabel(RegExp('Discover')).last);
    await tester.pumpAndSettle();
    final card = width();
    await tester.tap(find.text('Woven tote bag'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    final between = width();
    await tester.pumpAndSettle();
    expect(card, lessThan(between));
    expect(between, lessThan(width()));
  });

  testWidgets('seller: a period changes the numbers and the charts, and an order is sent', (tester) async {
    final shop = Shop();
    await start(tester, SellerDashboardScreen(shop), size: const Size(1280, 1400));
    await tester.tap(find.bySemanticsLabel('90d'));
    await tester.pumpAndSettle();
    expect(find.textContaining(_price(shop.numbers(90).sales, isRound: true)), findsWidgets);
    final chart = tester.widget<MonoChart>(find.byType(MonoChart));
    expect(chart.series.first.values.last, shop.numbers(90).sales / 100);
    final parts = tester.widget<MonoChartShare>(find.byType(MonoChartShare)).parts;
    expect(parts.fold<num>(0, (sum, part) => sum + part.value), closeTo(shop.numbers(90).sales / 100, 0.01));
    await tester.tap(find.text('SK-1048'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as sent'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await picture(tester, 'screen-seller-sent');
    expect(find.text('SK-1048 is sent'), findsOneWidget);
    expect(find.text('SK-1048'), findsNothing);
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
  });

  testWidgets('seller: each page has its content', (tester) async {
    final shop = Shop();
    await start(tester, SellerDashboardScreen(shop), size: const Size(1280, 1000));
    Future<void> open(String name) async {
      // The name in the navigation, and not a title in the page.
      final names = find.text(name).hitTestable();
      final entry = names.evaluate().indexed.firstWhere((item) => tester.getCenter(names.at(item.$1)).dx < 240).$1;
      await tester.tap(names.at(entry));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await picture(tester, 'screen-seller-${name.toLowerCase()}');
    }

    await open('Orders');
    await open('Products');
    await tester.tap(find.text('Stoneware cup'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, 'Large cup');
    await tester.tap(find.text('Save'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Large cup'), findsOneWidget);
    await open('Payouts');
    final next = shop.payout(0);
    expect(find.textContaining(_price(next.sales - next.fee)), findsWidgets);
    await open('Settings');
    await tester.tap(find.text('Pickup at the shop'));
    await tester.pumpAndSettle();
    expect(shop.deliveries, isNot(contains(Delivery.pickup)));
    await open('Posts');
    await tester.tap(find.text('Table lamp'));
    await tester.pumpAndSettle();
    expect(find.text('One lamp, three shades. This is the coral one.').hitTestable(), findsOneWidget);
  });

  testWidgets('seller: the button copies the orders of the period', (tester) async {
    final shop = Shop();
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await start(tester, SellerDashboardScreen(shop), size: const Size(1280, 800));
    await tester.tap(find.text('Copy the orders'));
    await tester.pump(const Duration(seconds: 1));
    expect(copied!.split('\n').length, shop.numbers(30).orders + 1);
    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('dashboard: Explore opens a video, and Create and the name of the shop open a sheet', (tester) async {
    final shop = Shop();
    await start(tester, DashboardScreen(shop));
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-explore');
    await tester.tap(find.text('Table lamp'));
    await tester.pumpAndSettle();
    expect(find.text(shop.posts[1].text), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^Back')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Create').last);
    await tester.pumpAndSettle();
    await picture(tester, 'screen-create');
    await tester.tap(find.bySemanticsLabel('Close').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('My page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sample shop').first);
    await tester.pumpAndSettle();
    await picture(tester, 'screen-switch');
    expect(find.text('Sample studio'), findsOneWidget);
  });

  testWidgets('edit: a photo from the sheet goes into the shop', (tester) async {
    final shop = Shop();
    await start(tester, EditProductScreen(shop, product: shop.products.first));
    await tester.tap(find.text('Change the photo'));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-photos');
    await tester.tap(find.bySemanticsLabel(RegExp('[Vv]ase')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(shop.products.first.photo, ProductPhoto.vase);
    await tester.pump(const Duration(seconds: 20));
  });

  test('the amounts of an order and of a payout add up', () {
    final shop = Shop();
    for (final order in shop.orders) {
      final amounts = order.amounts;
      expect(amounts.products - amounts.discount + amounts.delivery.cost, amounts.total);
      expect(amounts.discount * 100, amounts.products * amounts.percentOff, reason: 'No part of a cent');
    }
    for (var i = 1; i < shop.orders.length; i++) {
      expect(shop.orders[i].placed.isBefore(shop.orders[i - 1].placed), isTrue);
      expect(shop.orders[i].number, shop.orders[i - 1].number - 1);
    }
    expect(shop.payout(0).date.weekday, DateTime.wednesday);
    expect(shop.payout(1).to.add(const Duration(days: 1)).day, shop.payout(0).from.day);
  });

  testWidgets('comments: the sheet, a like, and a new comment', (tester) async {
    await start(tester, CommentsScreen(Shop()));
    await tester.tap(find.bySemanticsLabel(RegExp('^Comments, ')));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-comments-sheet');
    await tester.tap(find.bySemanticsLabel('Like the comment of Alex Kim'));
    await tester.pumpAndSettle();
    expect(find.textContaining('25'), findsWidgets);
    await tester.enterText(find.byType(EditableText), 'Beautiful work.');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Beautiful work.'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Reply to Toni Weber'));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, '@Toni Weber ');
  });

  testWidgets('comments: a comment that the user sends comes into view', (tester) async {
    await start(tester, CommentsScreen(Shop()));
    await tester.tap(find.bySemanticsLabel(RegExp('^Comments, ')));
    await tester.pumpAndSettle();
    await tester.drag(find.textContaining('Is the bag also'), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'My own comment');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    expect(find.text('My own comment').hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('Comments, 11'), findsOneWidget);
  });

  testWidgets('dashboard: the shop that the user selects is the current shop', (tester) async {
    await start(tester, DashboardScreen(Shop()));
    await tester.tap(find.text('Sample shop').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sample studio'));
    await tester.pumpAndSettle();
    expect(find.text('Sample studio'), findsOneWidget);
    expect(find.text('Sample shop'), findsNothing);
  });

  testWidgets('dashboard: a filter shows the orders of one state', (tester) async {
    final shop = Shop();
    await start(tester, DashboardScreen(shop));
    await tester.tap(find.text('Orders').last);
    await tester.pumpAndSettle();
    expect(find.byType(MonoListRow), findsNWidgets(30));
    await tester.tap(find.widgetWithText(MonoChip, 'Ready for pickup'));
    await tester.pumpAndSettle();
    final ready = shop.orders.take(30).where((order) => order.state == OrderState.ready);
    expect(find.byType(MonoListRow), findsNWidgets(ready.length));
    await picture(tester, 'screen-filtered');
  });

  testWidgets('dashboard: a side sheet covers no part of the page', (tester) async {
    await start(tester, DashboardScreen(Shop()), size: const Size(1280, 800));
    final before = tester.getRect(find.byType(MonoPageBody)).right;
    await tester.tap(find.byType(MonoAvatarButton));
    await tester.pumpAndSettle();
    expect(find.text('Switch shop'), findsOneWidget);
    expect(before - tester.getRect(find.byType(MonoPageBody)).right, 400);
  });

  testWidgets('seller: the table of the orders filters, changes a selection, and keeps its view behind an order', (
    tester,
  ) async {
    await start(tester, SellerDashboardScreen(Shop()), size: const Size(1280, 1400));
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Page 1 of '), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'alex');
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(find.text('Robin Meyer'), findsNothing);
    // The search marks a part of the name.
    expect(find.text('Alex Kim', findRichText: true), findsWidgets);
    await picture(tester, 'screen-orders-search');

    await tester.tap(find.text('SK-1048'));
    await tester.pumpAndSettle();
    expect(find.text('Mark as sent'), findsOneWidget);
    expect(find.byType(MonoSidebar).hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Robin Meyer'), findsNothing);
    expect(find.text('SK-1048'), findsOneWidget);
  });

  testWidgets('seller: an action changes the selected orders', (tester) async {
    await start(tester, SellerDashboardScreen(Shop()), size: const Size(1280, 1400));
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    for (final id in ['SK-1048', 'SK-1045']) {
      await tester.tap(find.bySemanticsLabel('Select $id'));
      await tester.pumpAndSettle();
    }
    expect(find.text('2 selected'), findsOneWidget);
    await picture(tester, 'screen-orders-selected');
    await tester.tap(find.widgetWithText(MonoButton, 'Mark as sent'));
    await tester.pumpAndSettle();
    expect(find.text('2 orders are sent'), findsOneWidget);
    expect(find.text('2 selected'), findsNothing);
  });

  testWidgets('seller: a turn of a tablet keeps the table of a chart, and the account opens a sheet', (tester) async {
    const tablet = Size(834, 1194);
    await start(tester, SellerDashboardScreen(Shop()), size: tablet);
    final chart = tester.state(find.byType(MonoChart));
    tester.view.physicalSize = tablet.flipped * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(MonoChart)), same(chart));
    await tester.tap(find.byType(MonoAvatarButton));
    await tester.pumpAndSettle();
    expect(find.text('Leave the demo'), findsOneWidget);
  });

  testWidgets('sign-in: a full number has its country code one time, and Close stops the next step', (tester) async {
    Future<void> open() async {
      await start(tester, const SizedBox());
      tester
          .state<NavigatorState>(find.byType(Navigator).last)
          .push(MonoPageRoute<void>(builder: (_) => const SignInScreen()))
          .ignore();
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), '+49 30 1234567');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send code'));
      await tester.pump(const Duration(milliseconds: 700));
    }

    await open();
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'\+49\s30\s1234567')), findsOneWidget);
    await open();
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pump(const Duration(milliseconds: 210));
    await tester.pumpAndSettle();
    expect(find.text('Enter the code'), findsNothing);
  });

  testWidgets('edit: Back asks before a change goes away, and a save closes the page', (tester) async {
    await start(tester, const SizedBox());
    void open() => tester
        .state<NavigatorState>(find.byType(Navigator).last)
        .push(MonoPageRoute<void>(builder: (_) => _edit()))
        .ignore();
    open();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EditProductScreen), findsNothing);
    open();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, 'A new name');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await picture(tester, 'screen-leave');
    await tester.tap(find.text('Continue to edit'));
    await tester.pumpAndSettle();
    expect(find.text('A new name'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.byType(EditProductScreen), findsNothing);
    open();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, 'A new name');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    for (var time = 0; time < 2000; time += 200) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Changes saved'), findsOneWidget);
    expect(find.byType(EditProductScreen), findsNothing);
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
  });

  for (final text in [1.0, 2.0]) {
    for (final (name, label, index, screen) in <(String, String, int, Widget Function())>[
      ('sign-in', 'Phone number', 0, () => SignInScreen(order: _order)),
      ('edit', 'Price', 1, () => _edit()),
    ]) {
      testWidgets('$name: in a low window, the keyboard covers no part of the field, text of $text', (tester) async {
        await start(tester, screen(), size: const Size(844, 390), text: text);
        const sides = FakeViewPadding(left: 47, right: 47, bottom: 21);
        tester.view
          ..padding = sides
          ..viewPadding = sides;
        await tester.pumpAndSettle();
        final field = find.byType(EditableText).at(index);
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        await tester.tap(field);
        await tester.pumpAndSettle();
        tester.view.viewInsets = const FakeViewPadding(bottom: 200);
        await tester.pumpAndSettle();
        final view = tester.getRect(find.ancestor(of: field, matching: find.byType(Scrollable)).first);
        expect(view.bottom, 190);
        expect(tester.getRect(find.text(label).first).top, greaterThanOrEqualTo(view.top));
        expect(tester.getRect(field).bottom, lessThanOrEqualTo(view.bottom));
      });
    }
  }

  testWidgets('edit: the description opens the editor for the full screen', (tester) async {
    await start(tester, _edit());
    await tester.tap(find.byType(MonoRichTextEditor));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-editor');
    expect(tester.takeException(), isNull);
  });

  for (final (name, screen) in [
    ('sign-in', () => SignInScreen(order: _order)),
    ('dashboard', () => DashboardScreen(Shop())),
    ('product', _product),
    ('comments', () => CommentsScreen(Shop())),
    ('edit', () => _edit()),
    ('seller', () => SellerDashboardScreen(Shop())),
  ]) {
    for (final (look, size, text, direction, brightness) in [
      ('phone', _phone, 1.0, TextDirection.ltr, Brightness.dark),
      ('light', _phone, 1.0, TextDirection.ltr, Brightness.light),
      ('large', _phone, 2.0, TextDirection.ltr, Brightness.dark),
      ('rtl', _phone, 1.0, TextDirection.rtl, Brightness.dark),
      ('wide', const Size(1280, 800), 1.0, TextDirection.ltr, Brightness.dark),
      ('small', const Size(320, 568), 1.3, TextDirection.ltr, Brightness.dark),
      ('side', const Size(844, 390), 1.0, TextDirection.ltr, Brightness.dark),
      ('tablet', const Size(834, 1194), 1.0, TextDirection.ltr, Brightness.dark),
      ('tablet-side', const Size(1194, 834), 1.0, TextDirection.ltr, Brightness.dark),
    ]) {
      testWidgets('$name has room: $look', (tester) async {
        await start(tester, screen(), size: size, text: text, direction: direction, brightness: brightness);
        expect(tester.takeException(), isNull);
        await picture(tester, 'screen-$name-$look');
      });
    }
  }
}

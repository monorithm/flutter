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
import 'package:monorithm_gallery/screens/comments.dart';
import 'package:monorithm_gallery/screens/dashboard.dart';
import 'package:monorithm_gallery/screens/edit_product.dart';
import 'package:monorithm_gallery/screens/product.dart';
import 'package:monorithm_gallery/screens/seller_dashboard.dart';
import 'package:monorithm_gallery/screens/shop.dart';
import 'package:monorithm_gallery/screens/sign_in.dart';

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
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size
      ..padding = const FakeViewPadding(top: 47, bottom: 34)
      ..viewPadding = const FakeViewPadding(top: 47, bottom: 34);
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

  Widget signIn() => SignInScreen(product: Product.bag, onSignedIn: (_) {});
  Widget product() => ProductScreen(Product.bag, backTo: 'Discover', onBuy: () {});

  testWidgets('sign-in: the number, then the code', (tester) async {
    BuildContext? done;
    await start(tester, SignInScreen(product: Product.bag, onSignedIn: (context) => done = context));
    await picture(tester, 'screen-sign-in');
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
    expect(done, isNotNull);
  });

  testWidgets('dashboard: the switch of the shop has a way back to the gallery', (tester) async {
    await start(tester, const SizedBox());
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last)
      ..push(MonoPageRoute<void>(builder: (_) => const DashboardScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text(shopName).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave the demo'));
    await tester.pumpAndSettle();
    expect(find.byType(DashboardScreen), findsNothing);
    expect(navigator.canPop(), isFalse);
  });

  testWidgets('dashboard: a period, an order, a product, and the sheet with its options', (tester) async {
    await start(tester, const DashboardScreen());
    await picture(tester, 'screen-dashboard');
    await tester.tap(find.bySemanticsLabel('7d'));
    await tester.pumpAndSettle();
    expect(find.textContaining('\u20ac4,210.00'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Sam Rivera'), 100, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sam Rivera'));
    await tester.pumpAndSettle();
    expect(find.text('SK-1048'), findsOneWidget);
    await picture(tester, 'screen-order');
    await tester.tap(find.bySemanticsLabel('Back to Overview'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('Discover')).last);
    await tester.pumpAndSettle();
    await picture(tester, 'screen-discover');
    await tester.tap(find.text('Woven tote bag'));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-product');
    await tester.tap(find.text('Choose the options'));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-options');
    await tester.tap(find.text('Seller delivery to Berlin'));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-delivery');
    await tester.tap(find.text('Pickup at the shop'));
    await tester.pumpAndSettle();
    expect(find.text('Pickup at the shop'), findsOneWidget);
    expect(find.text('Seller delivery to Berlin'), findsNothing);
    await tester.tap(find.bySemanticsLabel(RegExp('^Increase')));
    await tester.pumpAndSettle();
    expect(find.textContaining('\u20ac480.00'), findsOneWidget);
    await tester.tap(find.textContaining('Buy now'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in or create an account'), findsOneWidget);
    // After the sign-in, the user is again on the page of the product.
    await tester.enterText(find.byType(EditableText), '030 1234567');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send code'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '123456');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await picture(tester, 'screen-signed-in');
    expect(find.text('You are signed in'), findsOneWidget);
    expect(find.text('Choose the options'), findsOneWidget);
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    expect(find.text('You are signed in'), findsNothing);
  });

  testWidgets('dashboard: in a wide window, an order opens next to the navigation', (tester) async {
    await start(tester, const DashboardScreen(), size: const Size(1280, 800));
    await tester.tap(find.text('Sam Rivera'));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-order-wide');
    expect(find.text('Mark as sent').hitTestable(), findsOneWidget);
    expect(find.text('Explore').hitTestable(), findsOneWidget);
    await tester.tap(find.text('My page'));
    await tester.pumpAndSettle();
    expect(find.text('Orders to send').hitTestable(), findsOneWidget);
  });

  testWidgets('dashboard: the photo of a card moves to the page of the product', (tester) async {
    double width() => tester
        .widgetList<RawImage>(find.byType(RawImage))
        .indexed
        .map((image) => tester.getSize(find.byType(RawImage).at(image.$1)).width)
        .reduce(math.max);
    await start(tester, const DashboardScreen());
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

  testWidgets('seller: a period changes the numbers, and an order is sent', (tester) async {
    await start(tester, const SellerDashboardScreen(), size: const Size(1280, 1400));
    expect(find.textContaining('\u20ac214.00'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('QTD'));
    await tester.pumpAndSettle();
    expect(find.textContaining('\u20ac213.00'), findsOneWidget);
    await tester.tap(find.text('SK-1048'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as sent'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await picture(tester, 'screen-seller-sent');
    expect(find.text('SK-1048 is marked as sent'), findsOneWidget);
    expect(find.textContaining('\u20ac213.00'), findsOneWidget);
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
  });

  testWidgets('comments: the sheet, a like, and a new comment', (tester) async {
    await start(tester, const CommentsScreen());
    await tester.tap(find.bySemanticsLabel(RegExp('^Comments, ')));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-comments-sheet');
    await tester.tap(find.bySemanticsLabel('Like the comment of Sam Rivera'));
    await tester.pumpAndSettle();
    expect(find.textContaining('25'), findsWidgets);
    await tester.enterText(find.byType(EditableText), 'Beautiful work.');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Beautiful work.'), findsOneWidget);
  });

  testWidgets('comments: a comment that the user sends comes into view', (tester) async {
    await start(tester, const CommentsScreen());
    await tester.tap(find.bySemanticsLabel(RegExp('^Comments, ')));
    await tester.pumpAndSettle();
    await tester.drag(find.textContaining('Is the blue bag'), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'My own comment');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    expect(find.text('My own comment').hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('Comments, 13'), findsOneWidget);
  });

  testWidgets('dashboard: the shop that the user selects is the current shop', (tester) async {
    await start(tester, const DashboardScreen());
    await tester.tap(find.text(shopName).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Second shop'));
    await tester.pumpAndSettle();
    expect(find.text('Second shop'), findsOneWidget);
    expect(find.text(shopName), findsNothing);
  });

  testWidgets('dashboard: a filter shows the orders of one state', (tester) async {
    await start(tester, const DashboardScreen());
    await tester.tap(find.text('Orders').last);
    await tester.pumpAndSettle();
    expect(find.text('Kai Moreau'), findsOneWidget);
    await tester.tap(find.text('State'));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-filter');
    await tester.tap(find.text('Ready for pickup').last);
    await tester.pumpAndSettle();
    expect(find.text('Kai Moreau'), findsNothing);
    expect(find.text('Alex Kim'), findsOneWidget);
    await picture(tester, 'screen-filtered');
  });

  testWidgets('dashboard: a side sheet covers no part of the page', (tester) async {
    await start(tester, const DashboardScreen(), size: const Size(1280, 800));
    final before = tester.getRect(find.byType(MonoPageBody)).right;
    await tester.tap(find.byType(MonoAvatarButton));
    await tester.pumpAndSettle();
    expect(find.text('Switch shop'), findsOneWidget);
    expect(before - tester.getRect(find.byType(MonoPageBody)).right, 400);
  });

  testWidgets('seller: the table of the orders filters, changes a selection, and keeps its view behind an order', (
    tester,
  ) async {
    await start(tester, const SellerDashboardScreen(), size: const Size(1280, 1400));
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1 of 5'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'alex');
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(find.text('Sam Rivera'), findsNothing);
    // The search marks a part of the name.
    expect(find.text('Alex Kim', findRichText: true), findsWidgets);
    await picture(tester, 'screen-orders-search');

    await tester.tap(find.text('SK-1043'));
    await tester.pumpAndSettle();
    expect(find.text('Mark as sent'), findsOneWidget);
    expect(find.byType(MonoSidebar).hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Sam Rivera'), findsNothing);
    expect(find.text('SK-1043'), findsOneWidget);
  });

  testWidgets('seller: an action changes the selected orders', (tester) async {
    await start(tester, const SellerDashboardScreen(), size: const Size(1280, 1400));
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    final ready = find.descendant(of: find.byType(MonoBadge), matching: find.text('Ready for pickup'));
    final before = ready.evaluate().length;
    for (final number in ['SK-1048', 'SK-1036']) {
      await tester.tap(find.bySemanticsLabel('Select $number'));
      await tester.pumpAndSettle();
    }
    expect(find.text('2 selected'), findsOneWidget);
    await picture(tester, 'screen-orders-selected');
    await tester.tap(find.widgetWithText(MonoButton, 'Ready for pickup'));
    await tester.pumpAndSettle();
    expect(find.text('2 orders are ready'), findsOneWidget);
    expect(ready.evaluate().length, before + 2);
  });

  testWidgets('seller: a turn of a tablet keeps the table of a chart, and the account opens a sheet', (tester) async {
    const tablet = Size(834, 1194);
    await start(tester, const SellerDashboardScreen(), size: tablet);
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
          .push(MonoPageRoute<void>(builder: (_) => SignInScreen(onSignedIn: (_) {})))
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
        .push(MonoPageRoute<void>(builder: (_) => const EditProductScreen(Product.bag)))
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
      ('sign-in', 'Phone number', 0, () => SignInScreen(product: Product.bag, onSignedIn: (_) {})),
      ('edit', 'Price', 1, () => const EditProductScreen(Product.bag)),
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
    await start(tester, const EditProductScreen(Product.bag));
    await tester.tap(find.byType(MonoRichTextEditor));
    await tester.pumpAndSettle();
    await picture(tester, 'screen-editor');
    expect(tester.takeException(), isNull);
  });

  for (final (name, screen) in [
    ('sign-in', signIn),
    ('dashboard', DashboardScreen.new),
    ('product', product),
    ('comments', CommentsScreen.new),
    ('edit', () => const EditProductScreen(Product.bag)),
    ('seller', SellerDashboardScreen.new),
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

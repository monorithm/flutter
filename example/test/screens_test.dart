import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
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
    await tester.tap(find.bySemanticsLabel(RegExp('^Increase')));
    await tester.pumpAndSettle();
    expect(find.textContaining('\u20ac480.00'), findsOneWidget);
    await tester.tap(find.textContaining('Buy now'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in or create an account'), findsOneWidget);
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
    ]) {
      testWidgets('$name has room: $look', (tester) async {
        await start(tester, screen(), size: size, text: text, direction: direction, brightness: brightness);
        expect(tester.takeException(), isNull);
        await picture(tester, 'screen-$name-$look');
      });
    }
  }
}

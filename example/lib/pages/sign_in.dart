import '../gallery.dart';
import '../screens/shop.dart';
import '../screens/sign_in.dart';

final page = GalleryPage.screen(
  title: 'Sign-in',
  builder: (context) => SignInScreen(order: Amounts([OrderLine(demoShop.products.first, size: 'Medium')])),
);

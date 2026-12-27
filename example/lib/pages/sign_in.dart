import 'package:flutter/widgets.dart';

import '../gallery.dart';
import '../screens/shop.dart';
import '../screens/sign_in.dart';

final page = GalleryPage.screen(
  title: 'Sign-in',
  builder: (context) => SignInScreen(
    product: Product.bag,
    onSignedIn: (context) => Navigator.popUntil(context, (route) => route.isFirst),
  ),
);

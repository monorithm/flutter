import '../gallery.dart';
import '../screens/product.dart';
import '../screens/shop.dart';

final page = GalleryPage.screen(
  title: 'Product options',
  builder: (context) => ProductScreen(Product.bag, backTo: 'Gallery', onBuy: () {}),
);

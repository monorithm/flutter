import '../gallery.dart';
import '../screens/edit_product.dart';
import '../screens/shop.dart';

final page = GalleryPage.screen(
  title: 'Product description',
  builder: (context) => const EditProductScreen(Product.bag, backTo: 'Gallery'),
);

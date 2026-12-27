import '../gallery.dart';
import '../screens/comments.dart';
import '../screens/shop.dart';

final page = GalleryPage.screen(title: 'Comments', builder: (context) => CommentsScreen(demoShop));

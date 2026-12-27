import '../gallery.dart';
import '../screens/dashboard.dart';
import '../screens/shop.dart';

final page = GalleryPage.screen(title: 'Phone dashboard', builder: (context) => DashboardScreen(demoShop));

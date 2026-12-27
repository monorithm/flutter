import 'package:flutter/widgets.dart';

/// Tells the pages of a router in an app shell that the shell can put its bars into the first one.
///
/// On a phone, a detail page covers the bars of the shell. During the motion, the bars belong to the first level, which is a page
/// of the router. Thus the shell draws them in this page, below the detail page.
class RouterPages extends InheritedWidget {
  /// Tells it to the pages in [child].
  const RouterPages({super.key, required this.host, required super.child});

  /// The shell.
  final RouterPagesHost host;

  /// The shell gives new bars at each build.
  @override
  bool updateShouldNotify(RouterPages oldWidget) => true;
}

/// An app shell around the pages of a router.
abstract interface class RouterPagesHost {
  /// Adds a [page] that comes into the tree.
  void addPage(RouterPageState page);

  /// Removes a [page] that goes out of the tree.
  void removePage(RouterPageState page);

  /// Puts the bars around [child], the content of the [page], or keeps the page as it is.
  Widget buildPage(BuildContext context, RouterPageState page, Widget child);
}

/// The content of a page of a router. In an app shell, it can have the bars of the shell.
class RouterPage extends StatefulWidget {
  /// Makes the content of the page [route].
  const RouterPage({super.key, required this.route, required this.child});

  /// The page.
  final PageRoute<Object?> route;

  /// The content of the app.
  final Widget child;

  @override
  State<RouterPage> createState() => RouterPageState();
}

/// The state of a [RouterPage].
class RouterPageState extends State<RouterPage> {
  RouterPagesHost? _host;

  /// The page.
  PageRoute<Object?> get route => widget.route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final host = context.dependOnInheritedWidgetOfExactType<RouterPages>()?.host;
    if (host == _host) return;
    _host?.removePage(this);
    _host = host?..addPage(this);
  }

  @override
  void dispose() {
    _host?.removePage(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _host?.buildPage(context, this, widget.child) ?? widget.child;
}

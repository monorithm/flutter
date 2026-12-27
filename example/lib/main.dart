import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'home.dart';
import 'pages.g.dart';
import 'settings.dart';

void main() => runApp(const GalleryApp());

/// The gallery: a list of the pages, and a panel for the settings of the device.
class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key});

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  final GallerySettings _settings = GallerySettings();

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _settings,
    builder: (context, _) => MonoApp(
      title: 'Monorithm gallery',
      debugShowCheckedModeBanner: false,
      brightness: _settings.brightness,
      builder: (context, _) => SettingsFrame(settings: _settings, child: _app()),
    ),
  );

  Widget _app() => MonoApp(
    debugShowCheckedModeBanner: false,
    brightness: _settings.brightness,
    density: _settings.density,
    moreContrast: _settings.moreContrast,
    reducedMotion: _settings.reducedMotion,
    locale: _settings.direction == TextDirection.ltr ? const Locale('en') : const Locale('ar'),
    supportedLocales: const [Locale('en'), Locale('ar')],
    onGenerateRoute: (settings) => MonoPageRoute<void>(
      settings: settings,
      builder: (context) => switch (pages.where((page) => page.route == settings.name)) {
        Iterable(isEmpty: true) => const HomeScreen(),
        final found => PageScreen(found.first),
      },
    ),
    builder: (context, navigator) => AnnotatedRegion(
      value: context.mono.brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: GallerySettingsScope(settings: _settings, child: navigator!),
    ),
  );
}

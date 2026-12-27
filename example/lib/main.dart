import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'home.dart';
import 'media/gallery_sounds.dart';
import 'pages.g.dart';
import 'settings.dart';

void main() => runApp(GalleryApp(soundPlayer: GallerySounds.ofDevice()));

/// The gallery: a list of the pages, and a panel for the settings of the device.
class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key, this.soundPlayer, this.settings, this.navigatorKey});

  /// Plays the sounds of the moments. Null: the gallery has no sounds.
  final MonoSoundPlayer? soundPlayer;

  /// The settings, for a tool that changes them. Null: the gallery makes its own ones, with [soundPlayer].
  final GallerySettings? settings;

  /// The navigator of the pages, for a tool that opens them.
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  late final GallerySettings _settings = widget.settings ?? GallerySettings(soundPlayer: widget.soundPlayer);

  @override
  void dispose() {
    if (widget.settings == null) _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _settings,
    builder: (context, _) => MonoApp(
      title: 'Monorithm gallery',
      debugShowCheckedModeBanner: false,
      brightness: _settings.brightness,
      haptics: _settings.haptics,
      sound: _settings.sound,
      soundPlayer: _settings.soundPlayer,
      builder: (context, _) => SettingsFrame(settings: _settings, child: _app()),
    ),
  );

  Widget _app() => MonoApp(
    navigatorKey: widget.navigatorKey,
    debugShowCheckedModeBanner: false,
    brightness: _settings.brightness,
    density: _settings.density,
    moreContrast: _settings.moreContrast,
    reducedMotion: _settings.reducedMotion,
    haptics: _settings.haptics,
    // The player comes from the app around this one.
    sound: _settings.sound,
    locale: _settings.direction == TextDirection.ltr ? const Locale('en') : const Locale('ar'),
    supportedLocales: const [Locale('en'), Locale('ar')],
    onGenerateRoute: (settings) => MonoPageRoute<void>(
      settings: settings,
      builder: (context) => switch (pages.where((page) => page.route == settings.name)) {
        Iterable(isEmpty: true) => const HomeScreen(),
        final found => PageScreen(found.first),
      },
    ),
    builder: (context, navigator) => GallerySettingsScope(settings: _settings, child: navigator!),
  );
}

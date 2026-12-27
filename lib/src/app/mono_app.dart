import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../base/announcer.dart';
import '../base/keyboard_space.dart';
import '../base/last_input.dart';
import '../base/tab_order.dart';
import '../feedback/moments.dart';
import '../l10n/scripts.dart';
import '../theme/mono_theme.dart';
import '../theme/theme_defaults.dart';
import '../tokens/tokens.g.dart';
import 'mono_page_route.dart';
import 'page_keys.dart';
import 'scroll_behavior.dart';
import 'shared_photo.dart';
import 'status_bar_style.dart';
import 'tip_layer.dart';
import 'toast_layer.dart';

/// The root of an app: the theme, the pages, the scroll, the messages for a screen reader, and the layers of the
/// toasts and the tooltips.
///
/// It uses the widgets layer of Flutter. An app with a different root, for example `MaterialApp` or `CupertinoApp`, uses a
/// [MonoRoot] in place of this widget.
class MonoApp extends StatelessWidget {
  /// Makes an app with a [Navigator].
  const MonoApp({
    super.key,
    this.navigatorKey,
    this.home,
    this.routes = const {},
    this.initialRoute,
    this.onGenerateRoute,
    this.onGenerateInitialRoutes,
    this.onUnknownRoute,
    this.navigatorObservers = const [],
    this.builder,
    this.title,
    this.onGenerateTitle,
    this.locale,
    this.localizationsDelegates,
    this.supportedLocales = const [Locale('en', 'US')],
    this.localeListResolutionCallback,
    this.localeResolutionCallback,
    this.color,
    this.restorationScopeId,
    this.debugShowCheckedModeBanner = true,
    this.brightness,
    this.density,
    this.moreContrast,
    this.reducedMotion,
    this.haptics = true,
    this.sound = MonoSoundLevel.alerts,
    this.soundPlayer,
    this.isRecording = false,
    this.onMoment,
  }) : routerConfig = null;

  /// Makes an app with a router.
  const MonoApp.router({
    super.key,
    required RouterConfig<Object> this.routerConfig,
    this.builder,
    this.title,
    this.onGenerateTitle,
    this.locale,
    this.localizationsDelegates,
    this.supportedLocales = const [Locale('en', 'US')],
    this.localeListResolutionCallback,
    this.localeResolutionCallback,
    this.color,
    this.restorationScopeId,
    this.debugShowCheckedModeBanner = true,
    this.brightness,
    this.density,
    this.moreContrast,
    this.reducedMotion,
    this.haptics = true,
    this.sound = MonoSoundLevel.alerts,
    this.soundPlayer,
    this.isRecording = false,
    this.onMoment,
  }) : navigatorKey = null,
       home = null,
       routes = const {},
       initialRoute = null,
       onGenerateRoute = null,
       onGenerateInitialRoutes = null,
       onUnknownRoute = null,
       navigatorObservers = const [];

  /// See [WidgetsApp.navigatorKey].
  final GlobalKey<NavigatorState>? navigatorKey;

  /// The first page.
  final Widget? home;

  /// The pages with a name.
  final Map<String, WidgetBuilder> routes;

  /// The name of the first page.
  final String? initialRoute;

  /// Makes a page for a name that is not in [routes].
  final RouteFactory? onGenerateRoute;

  /// Makes the first pages from [initialRoute], for example a list and its detail for a deep link.
  final InitialRouteListFactory? onGenerateInitialRoutes;

  /// Makes a page for a name that nothing knows.
  final RouteFactory? onUnknownRoute;

  /// The observers of the [Navigator].
  final List<NavigatorObserver> navigatorObservers;

  /// The router. Only [MonoApp.router] has it.
  final RouterConfig<Object>? routerConfig;

  /// Adds widgets between the theme and the pages.
  final TransitionBuilder? builder;

  /// The name of the app for the system. On the web it is the title of the browser tab. With null, the tab keeps the title of
  /// the page.
  final String? title;

  /// Makes the name of the app in the language of the user.
  final GenerateAppTitle? onGenerateTitle;

  /// The language. Null: the language of the system.
  final Locale? locale;

  /// The texts of the app. Add a delegate of `MonoLocalizations` to translate the texts of the package.
  final Iterable<LocalizationsDelegate<dynamic>>? localizationsDelegates;

  /// The languages of the app.
  final Iterable<Locale> supportedLocales;

  /// Selects a language from those of the system.
  final LocaleListResolutionCallback? localeListResolutionCallback;

  /// Selects a language from the first language of the system. [localeListResolutionCallback] comes before it.
  final LocaleResolutionCallback? localeResolutionCallback;

  /// The color of the app in the task list of the system. Null: the accent color of the theme.
  final Color? color;

  /// See [WidgetsApp.restorationScopeId].
  final String? restorationScopeId;

  /// False removes the sign of the debug mode.
  final bool debugShowCheckedModeBanner;

  /// The dark theme or the light theme. Null: the setting of the system.
  final Brightness? brightness;

  /// Touch or pointer. Null: the density of the platform.
  final MonoDensity? density;

  /// More contrast. Null: the setting of the system.
  final bool? moreContrast;

  /// Reduced motion. Null: the setting of the system.
  final bool? reducedMotion;

  /// False is the setting of the user for no haptics. The app of a phone or of a tablet has haptics, and a page in a browser has
  /// none. An Android app needs the permission `android.permission.VIBRATE` in its manifest.
  final bool haptics;

  /// The setting of the user for the sounds.
  final MonoSoundLevel sound;

  /// Plays the sounds. Null: the app has no sounds. Keep one object: a new player loads all the sounds again.
  final MonoSoundPlayer? soundPlayer;

  /// True while the app records with its own microphone or camera, and in a call: no haptic and no sound starts.
  final bool isRecording;

  /// Gets each moment of the components, for example to count them. The haptics and the sounds do not need it.
  final MonoMomentHandler? onMoment;

  Widget _wrap(BuildContext context, Widget? child) => MonoRoot(
    brightness: brightness,
    density: density,
    moreContrast: moreContrast,
    reducedMotion: reducedMotion,
    haptics: haptics,
    sound: sound,
    soundPlayer: soundPlayer,
    isRecording: isRecording,
    onMoment: onMoment,
    child: Builder(
      builder: (context) {
        final pages = child == null ? null : SharedPhotoScope(child: child);
        return builder?.call(context, pages) ?? pages ?? const SizedBox.shrink();
      },
    ),
  );

  static PageRoute<T> _route<T>(RouteSettings settings, WidgetBuilder builder) =>
      MonoPageRoute<T>(settings: settings, builder: builder);

  @override
  Widget build(BuildContext context) {
    final theme =
        brightness ?? MediaQuery.maybePlatformBrightnessOf(context) ?? PlatformDispatcher.instance.platformBrightness;
    final color = this.color ?? MonoTokens(brightness: theme).color.accent;
    if (routerConfig case final routerConfig?) {
      return WidgetsApp.router(
        routerConfig: routerConfig,
        builder: _wrap,
        title: title,
        onGenerateTitle: onGenerateTitle,
        color: color,
        locale: locale,
        localizationsDelegates: [...?localizationsDelegates, const _DirectionDelegate()],
        supportedLocales: supportedLocales,
        localeListResolutionCallback: localeListResolutionCallback,
        localeResolutionCallback: localeResolutionCallback,
        restorationScopeId: restorationScopeId,
        debugShowCheckedModeBanner: debugShowCheckedModeBanner,
      );
    }
    return WidgetsApp(
      navigatorKey: navigatorKey,
      home: home,
      routes: routes,
      initialRoute: initialRoute,
      onGenerateRoute: onGenerateRoute,
      onGenerateInitialRoutes: onGenerateInitialRoutes,
      onUnknownRoute: onUnknownRoute,
      navigatorObservers: navigatorObservers,
      pageRouteBuilder: _route,
      builder: _wrap,
      title: title,
      onGenerateTitle: onGenerateTitle,
      color: color,
      locale: locale,
      localizationsDelegates: [...?localizationsDelegates, const _DirectionDelegate()],
      supportedLocales: supportedLocales,
      localeListResolutionCallback: localeListResolutionCallback,
      localeResolutionCallback: localeResolutionCallback,
      restorationScopeId: restorationScopeId,
      debugShowCheckedModeBanner: debugShowCheckedModeBanner,
    );
  }
}

/// Gives the direction of the layout for a language that a user reads from right to left. A delegate of the app for
/// [WidgetsLocalizations], for example of the package flutter_localizations, takes its place.
class _DirectionDelegate extends LocalizationsDelegate<WidgetsLocalizations> {
  const _DirectionDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) => SynchronousFuture(
    localeDirection(locale) == TextDirection.rtl ? const _RtlLocalizations() : const DefaultWidgetsLocalizations(),
  );

  @override
  bool shouldReload(_DirectionDelegate old) => false;
}

class _RtlLocalizations extends DefaultWidgetsLocalizations {
  const _RtlLocalizations();

  @override
  TextDirection get textDirection => TextDirection.rtl;
}

/// All that the components need above the pages: the theme, the text, the scroll, the moments, the messages for a screen
/// reader, and the layers of the toasts and the tooltips. [MonoApp] has one.
///
/// An app with a different root puts it in the builder of that root, and gives it the brightness of its own theme:
///
/// ```dart
/// MaterialApp(
///   themeMode: themeMode,
///   builder: (context, child) => MonoRoot(brightness: Theme.of(context).brightness, child: child!),
///   home: home,
/// )
/// ```
///
/// With no [brightness], it follows the setting of the device, and not the `themeMode` of a `MaterialApp`.
///
/// The components also show with no [MonoRoot]. But the toasts, the tooltips, the haptics, the sounds, and the messages for a
/// screen reader need it.
///
/// A bar directly above the on-screen keyboard, for example the one with Next of a number keyboard, is a part of the keyboard
/// for the app: `MediaQuery.viewInsets` in [child] has its height. Thus a page that keeps out of the keyboard also keeps out of
/// the bar.
class MonoRoot extends StatefulWidget {
  /// Puts the parts around [child], for example around the navigator of an app.
  const MonoRoot({
    super.key,
    this.brightness,
    this.density,
    this.moreContrast,
    this.reducedMotion,
    this.haptics = true,
    this.sound = MonoSoundLevel.alerts,
    this.soundPlayer,
    this.isRecording = false,
    this.onMoment,
    required this.child,
  });

  /// See [MonoTheme.brightness].
  final Brightness? brightness;

  /// See [MonoTheme.density].
  final MonoDensity? density;

  /// See [MonoTheme.moreContrast].
  final bool? moreContrast;

  /// See [MonoTheme.reducedMotion].
  final bool? reducedMotion;

  /// See [MonoApp.haptics].
  final bool haptics;

  /// See [MonoApp.sound].
  final MonoSoundLevel sound;

  /// See [MonoApp.soundPlayer].
  final MonoSoundPlayer? soundPlayer;

  /// See [MonoApp.isRecording].
  final bool isRecording;

  /// Gets each moment of the components.
  final MonoMomentHandler? onMoment;

  /// The app.
  final Widget child;

  @override
  State<MonoRoot> createState() => _MonoRootState();
}

class _MonoRootState extends State<MonoRoot> {
  final PageTabOrder _tabOrder = PageTabOrder();

  @override
  void initState() {
    super.initState();
    LastInput.instance.hold();
  }

  @override
  void dispose() {
    LastInput.instance.release();
    super.dispose();
  }

  /// The app, with the motion of the shared photos if no app of a different library around it has it.
  Widget _photos(BuildContext context) =>
      HeroControllerScope.maybeOf(context) == null ? SharedPhotoScope(child: widget.child) : widget.child;

  @override
  Widget build(BuildContext context) => MonoTheme(
    brightness: widget.brightness,
    density: widget.density,
    moreContrast: widget.moreContrast,
    reducedMotion: widget.reducedMotion,
    child: MonoFeedbackOutput(
      haptics: widget.haptics,
      sound: widget.sound,
      soundPlayer: widget.soundPlayer,
      isRecording: widget.isRecording,
      child: MonoFeedback(
        onMoment: widget.onMoment,
        child: ScrollConfiguration(
          behavior: const MonoScrollBehavior(),
          child: ThemeDefaults(
            child: KeyboardSpace(
              child: Builder(
                builder: (context) => PageStatusBar(
                  // A page with no app bar has the correct signs in the status bar.
                  theme: context.mono.brightness,
                  child: ColoredBox(
                    color: context.mono.color.bg,
                    child: AnnouncerHost(
                      child: TipLayer(
                        child: ToastLayer(
                          child: PageKeys(
                            child: FocusTraversalGroup(policy: _tabOrder, child: _photos(context)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

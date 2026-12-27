import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../base/announcer.dart';
import '../base/last_input.dart';
import '../base/text_style.dart';
import '../feedback/moments.dart';
import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'mono_page_route.dart';
import 'scroll_behavior.dart';
import 'shared_photo.dart';
import 'tip_layer.dart';
import 'toast_layer.dart';

/// The root of an app: the theme, the pages, the scroll, the messages for a screen reader, and the layers of the
/// toasts and the tooltips.
///
/// It uses the widgets layer of Flutter. An app with `MaterialApp` or `CupertinoApp` can put a [MonoRoot] in its builder in
/// place of this widget.
class MonoApp extends StatelessWidget {
  /// Makes an app with a [Navigator].
  const MonoApp({
    super.key,
    this.navigatorKey,
    this.home,
    this.routes = const {},
    this.initialRoute,
    this.onGenerateRoute,
    this.onUnknownRoute,
    this.navigatorObservers = const [],
    this.builder,
    this.title = '',
    this.onGenerateTitle,
    this.locale,
    this.localizationsDelegates,
    this.supportedLocales = const [Locale('en', 'US')],
    this.localeListResolutionCallback,
    this.restorationScopeId,
    this.debugShowCheckedModeBanner = true,
    this.brightness,
    this.density,
    this.moreContrast,
    this.reducedMotion,
    this.onMoment,
  }) : routerConfig = null;

  /// Makes an app with a router.
  const MonoApp.router({
    super.key,
    required RouterConfig<Object> this.routerConfig,
    this.builder,
    this.title = '',
    this.onGenerateTitle,
    this.locale,
    this.localizationsDelegates,
    this.supportedLocales = const [Locale('en', 'US')],
    this.localeListResolutionCallback,
    this.restorationScopeId,
    this.debugShowCheckedModeBanner = true,
    this.brightness,
    this.density,
    this.moreContrast,
    this.reducedMotion,
    this.onMoment,
  }) : navigatorKey = null,
       home = null,
       routes = const {},
       initialRoute = null,
       onGenerateRoute = null,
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

  /// Makes a page for a name that nothing knows.
  final RouteFactory? onUnknownRoute;

  /// The observers of the [Navigator].
  final List<NavigatorObserver> navigatorObservers;

  /// The router. Only [MonoApp.router] has it.
  final RouterConfig<Object>? routerConfig;

  /// Adds widgets between the theme and the pages.
  final TransitionBuilder? builder;

  /// The name of the app for the system.
  final String title;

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

  /// Gets each moment of the components, for example for a haptic or a sound.
  final MonoMomentHandler? onMoment;

  Widget _wrap(BuildContext context, Widget? child) => MonoRoot(
    brightness: brightness,
    density: density,
    moreContrast: moreContrast,
    reducedMotion: reducedMotion,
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
    // The color of the app in the task list of the system.
    final color = MonoColor.dark.accent;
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
  Future<WidgetsLocalizations> load(Locale locale) =>
      SynchronousFuture(_isRtl(locale) ? const _RtlLocalizations() : const DefaultWidgetsLocalizations());

  static bool _isRtl(Locale locale) => switch (locale.scriptCode) {
    'Arab' || 'Hebr' || 'Thaa' || 'Nkoo' || 'Adlm' => true,
    null => const {
      'ar', 'ckb', 'dv', 'fa', 'he', 'iw', 'ps', 'sd', 'syr', 'ug', 'ur', 'yi', //
    }.contains(locale.languageCode),
    _ => false,
  };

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
class MonoRoot extends StatefulWidget {
  /// Puts the parts around [child], for example around the navigator of an app.
  const MonoRoot({
    super.key,
    this.brightness,
    this.density,
    this.moreContrast,
    this.reducedMotion,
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

  /// Gets each moment of the components.
  final MonoMomentHandler? onMoment;

  /// The app.
  final Widget child;

  @override
  State<MonoRoot> createState() => _MonoRootState();
}

class _MonoRootState extends State<MonoRoot> {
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

  @override
  Widget build(BuildContext context) => MonoTheme(
    brightness: widget.brightness,
    density: widget.density,
    moreContrast: widget.moreContrast,
    reducedMotion: widget.reducedMotion,
    child: MonoFeedback(
      onMoment: widget.onMoment,
      child: ScrollConfiguration(
        behavior: const MonoScrollBehavior(),
        child: Builder(
          builder: (context) => DefaultTextStyle(
            style: textStyleOf(context, MonoTextSize.body),
            child: ColoredBox(
              color: context.mono.color.bg,
              child: AnnouncerHost(
                child: TipLayer(child: ToastLayer(child: widget.child)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

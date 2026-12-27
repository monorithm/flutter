import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/mono_app.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/feedback/moments.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

/// The window sizes of the tests.
abstract final class Windows {
  /// The narrowest phone.
  static const Size narrow = Size(320, 640);

  /// A phone in portrait.
  static const Size phone = Size(390, 844);

  /// A phone in landscape.
  static const Size landscape = Size(844, 390);

  /// A tablet in portrait.
  static const Size tablet = Size(834, 1194);

  /// A computer.
  static const Size desktop = Size(1280, 800);
}

/// The values around the widget of a test.
@immutable
final class Around {
  /// The default is a phone in the dark theme.
  const Around({
    this.size = Windows.phone,
    this.brightness = Brightness.dark,
    this.density = MonoDensity.touch,
    this.direction = TextDirection.ltr,
    this.textSize = 1,
    this.reducedMotion = false,
    this.moreContrast = false,
    this.locale = const Locale('en'),
    this.keyboard = 0,
    this.padding = EdgeInsets.zero,
  });

  /// The window.
  final Size size;

  /// The theme.
  final Brightness brightness;

  /// The density.
  final MonoDensity density;

  /// The direction of the layout.
  final TextDirection direction;

  /// The text size of the user, for example 2 for 200 %.
  final double textSize;

  /// The option for reduced motion.
  final bool reducedMotion;

  /// The option for more contrast.
  final bool moreContrast;

  /// The language.
  final Locale locale;

  /// The height of the on-screen keyboard.
  final double keyboard;

  /// The safe areas.
  final EdgeInsets padding;

  /// The same values with some changes.
  Around copyWith({
    Size? size,
    Brightness? brightness,
    MonoDensity? density,
    TextDirection? direction,
    double? textSize,
    bool? reducedMotion,
    bool? moreContrast,
    Locale? locale,
    double? keyboard,
    EdgeInsets? padding,
  }) => Around(
    size: size ?? this.size,
    brightness: brightness ?? this.brightness,
    density: density ?? this.density,
    direction: direction ?? this.direction,
    textSize: textSize ?? this.textSize,
    reducedMotion: reducedMotion ?? this.reducedMotion,
    moreContrast: moreContrast ?? this.moreContrast,
    locale: locale ?? this.locale,
    keyboard: keyboard ?? this.keyboard,
    padding: padding ?? this.padding,
  );

  @override
  String toString() => [
    '${size.width.round()} px',
    brightness.name,
    density.name,
    direction.name,
    '${(textSize * 100).round()} %',
    if (reducedMotion) 'reduced motion',
    if (moreContrast) 'more contrast',
  ].join(', ');
}

/// The key of the part that a picture shows.
const Key pictureKey = ValueKey('picture');

/// The functions of a test of this package.
extension MonoTester on WidgetTester {
  /// Shows [child] in an app. The result is the list of the moments, which grows during the test.
  ///
  /// Call it again with different values of [around] to change them while the widget is there.
  Future<List<MonoMomentEvent>> pumpMono(
    Widget child, {
    Around around = const Around(),
    Alignment? alignment = Alignment.center,
    List<MonoMomentEvent>? moments,
    Widget Function(BuildContext context, Widget? child)? builder,
    GlobalKey<NavigatorState>? navigatorKey,
    bool settle = true,
  }) async {
    final log = moments ?? <MonoMomentEvent>[];
    view
      ..devicePixelRatio = 1
      ..physicalSize = around.size
      ..padding = FakeViewPadding(
        top: around.padding.top,
        bottom: around.keyboard > 0 ? 0 : around.padding.bottom,
        left: around.padding.left,
        right: around.padding.right,
      )
      ..viewPadding = FakeViewPadding(
        top: around.padding.top,
        bottom: around.padding.bottom,
        left: around.padding.left,
        right: around.padding.right,
      )
      ..viewInsets = FakeViewPadding(bottom: around.keyboard);
    addTearDown(view.reset);
    // The layers above the page, for example the toasts, also get this text size.
    platformDispatcher.textScaleFactorTestValue = around.textSize;
    addTearDown(platformDispatcher.clearTextScaleFactorTestValue);
    await pumpWidget(
      MonoApp(
        navigatorKey: navigatorKey,
        brightness: around.brightness,
        density: around.density,
        reducedMotion: around.reducedMotion,
        moreContrast: around.moreContrast,
        locale: around.locale,
        supportedLocales: [around.locale],
        debugShowCheckedModeBanner: false,
        // Many tests read the calls to the system. The output of the haptics has its own tests.
        haptics: false,
        onMoment: log.add,
        home: _Page(alignment: alignment, child: child),
        // As in an app, the direction comes from the language, above the theme.
        localizationsDelegates: [_Direction(around.direction)],
        builder: builder,
      ),
    );
    if (settle) await pumpAndSettle();
    return log;
  }

  /// The tokens at the place of the widget of [finder].
  MonoTokens monoAt(Finder finder) => MonoTheme.of(element(finder));

  /// The widgets that build in the next frame after [work], [time] later.
  Future<List<Widget>> buildsAfter(VoidCallback work, {Duration time = Duration.zero}) async {
    final built = <Widget>[];
    work();
    debugOnRebuildDirtyWidget = (element, _) => built.add(element.widget);
    try {
      await pump(time);
    } finally {
      debugOnRebuildDirtyWidget = null;
    }
    return built;
  }

  /// The render objects that paint in the next frame after [work], for example after a scroll.
  Future<List<RenderObject>> paintsAfter(VoidCallback work) async {
    final painted = <RenderObject>[];
    work();
    debugOnProfilePaint = painted.add;
    try {
      await pump();
    } finally {
      debugOnProfilePaint = null;
    }
    return painted;
  }

  /// Presses [finder] with a mouse.
  Future<void> click(Finder finder) => tap(finder, kind: PointerDeviceKind.mouse);

  /// Moves a mouse over [finder]. The mouse goes away at the end of the test.
  Future<TestGesture> hover(Finder finder) async {
    final mouse = await createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(getCenter(finder));
    await pump();
    return mouse;
  }

  /// Presses Tab [times] times, or Shift and Tab.
  Future<void> tab({int times = 1, bool back = false}) async {
    if (back) await sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    for (var i = 0; i < times; i++) {
      await sendKeyEvent(LogicalKeyboardKey.tab);
    }
    if (back) await sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await pump();
  }

  /// The user wants bold text, higher lines, and more space between the letters and the words. [Text] applies these options.
  void useTextOptions() {
    platformDispatcher
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(boldText: true)
      ..lineHeightScaleFactorOverrideTestValue = 2
      ..letterSpacingOverrideTestValue = 2
      ..wordSpacingOverrideTestValue = 4;
    addTearDown(platformDispatcher.clearAllTestValues);
  }

  /// The user wants lines that are [factor] times as high as the text. Null gives the lines of the design.
  void useLineHeight(double? factor) {
    // A null value from the setter stays, also after a new value. Thus a test must not set null.
    platformDispatcher.clearLineHeightScaleFactorOverrideTestValue();
    if (factor != null) platformDispatcher.lineHeightScaleFactorOverrideTestValue = factor;
    addTearDown(platformDispatcher.clearLineHeightScaleFactorOverrideTestValue);
  }

  /// Sends the Back of the system, for example the back button of an Android phone.
  Future<void> systemBack() async {
    await binding.handlePopRoute();
    await pump();
  }

  /// The semantics of [finder].
  SemanticsData semanticsOf(Finder finder) => nodeOf(finder).getSemanticsData();

  /// The semantics node of the widget of [finder]: its own node, the first node in it, or the node that it is a part of.
  ///
  /// `getSemantics` looks only up. For a widget with a `Listener` around its semantics, it gives the node of the page.
  SemanticsNode nodeOf(Finder finder) {
    SemanticsNode? find(RenderObject object) {
      final own = object.debugSemantics;
      if (own != null && !own.isMergedIntoParent) return own;
      SemanticsNode? first;
      object.visitChildrenForSemantics((child) => first ??= find(child));
      return first;
    }

    return find(element(finder).findRenderObject()!) ?? getSemantics(finder);
  }

  /// All names, values, and hints on the screen in the reading order, one text for each node.
  List<String> spoken() => [
    for (final node in semantics.simulatedAccessibilityTraversal())
      [node.label, node.value, node.hint].where((text) => text.isNotEmpty).join(' | '),
  ]..removeWhere((text) => text.isEmpty);

  /// The light of the point [at] now and in each frame of the next quarter of a second, from 0 to 255. See [goesOneWay].
  Future<List<int>> lightsAt(Offset at) async {
    final pictures = <ui.Image>[];
    void take() =>
        pictures.add((binding.renderViews.first.debugLayer! as OffsetLayer).toImageSync(at & const Size(1, 1)));
    take();
    for (var i = 0; i < 16; i++) {
      await pump(const Duration(milliseconds: 16));
      take();
    }
    return (await runAsync(() async {
      final lights = <int>[];
      for (final picture in pictures) {
        final point = (await picture.toByteData())!;
        picture.dispose();
        lights.add((point.getUint8(0) * 299 + point.getUint8(1) * 587 + point.getUint8(2) * 114) ~/ 1000);
      }
      return lights;
    }))!;
  }

  /// Saves a picture of the page to `build/pictures/<name>.png`, only when the tests run with
  /// `--dart-define=PICTURES=true`.
  Future<void> picture(String name, {Finder? of, double pixelRatio = 2}) async {
    if (!const bool.fromEnvironment('PICTURES')) return;
    final target = of ?? find.byKey(pictureKey);
    final box = firstRenderObject<RenderRepaintBoundary>(target);
    await runAsync(() async {
      final image = await box.toImage(pixelRatio: pixelRatio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('build/pictures/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
    });
  }
}

/// The light of a point goes from its start to its end with no flash between them. See [MonoTester.lightsAt].
final Matcher goesOneWay = predicate((List<int> lights) {
  var way = 0;
  for (var i = 1; i < lights.length; i++) {
    way += (lights[i] - lights[i - 1]).abs();
  }
  return way - (lights.last - lights.first).abs() <= 4;
}, 'goes from its start to its end with no flash');

class _Direction extends LocalizationsDelegate<WidgetsLocalizations> {
  const _Direction(this.direction);

  final TextDirection direction;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) => SynchronousFuture(_Localizations(direction));

  @override
  bool shouldReload(_Direction old) => old.direction != direction;
}

class _Localizations extends DefaultWidgetsLocalizations {
  const _Localizations(this.textDirection);

  @override
  final TextDirection textDirection;
}

class _Page extends StatelessWidget {
  const _Page({required this.alignment, required this.child});

  final Alignment? alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    key: pictureKey,
    child: ColoredBox(
      color: context.mono.color.bg,
      child: alignment == null ? child : Align(alignment: alignment!, child: child),
    ),
  );
}

/// A press moment of [source], for a comparison with the list of `pumpMono`.
MonoMomentEvent moment(MonoMoment moment, String source, {String? variant}) =>
    MonoMomentEvent(moment, source: source, variant: variant);

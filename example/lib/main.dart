import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'gallery.dart';
import 'pages.g.dart';

void main() => runApp(const GalleryApp());

/// The gallery: a list of the pages, and controls for the settings of the device.
class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key});

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  static const _textSizes = [1.0, 1.3, 1.6, 2.0];

  // A null value is the setting of the device.
  Brightness _brightness = Brightness.dark;
  TextDirection _direction = TextDirection.ltr;
  MonoDensity? _density;
  double? _textSize;
  bool? _moreContrast;
  bool? _reducedMotion;

  @override
  Widget build(BuildContext context) => MonoApp(
    title: 'Monorithm gallery',
    debugShowCheckedModeBanner: false,
    brightness: _brightness,
    density: _density,
    moreContrast: _moreContrast,
    reducedMotion: _reducedMotion,
    locale: _direction == TextDirection.ltr ? const Locale('en') : const Locale('ar'),
    supportedLocales: const [Locale('en'), Locale('ar')],
    onGenerateRoute: (settings) => MonoPageRoute<void>(
      settings: settings,
      builder: (context) => switch (pages.where((page) => page.route == settings.name)) {
        Iterable(isEmpty: true) => const _PageList(),
        final found => _PageScreen(found.first),
      },
    ),
    builder: (context, navigator) => _withSettings(context, navigator!),
  );

  /// The settings are above the navigator, thus each route and each overlay gets them.
  Widget _withSettings(BuildContext context, Widget navigator) {
    final device = MediaQuery.of(context);
    final isDark = _brightness == Brightness.dark;
    final isLtr = _direction == TextDirection.ltr;
    final density = context.mono.density;
    final isTouch = density == MonoDensity.touch;
    final textSize = _textSize ?? device.textScaler.scale(10) / 10;
    final moreContrast = _moreContrast ?? device.highContrast;
    final reducedMotion = _reducedMotion ?? device.disableAnimations;
    _Control control(String label, VoidCallback change) => (label: label, onPressed: () => setState(change));

    return MediaQuery(
      data: device.copyWith(
        platformBrightness: _brightness,
        textScaler: _textSize == null ? null : TextScaler.linear(textSize),
        highContrast: moreContrast,
        disableAnimations: reducedMotion,
      ),
      child: AnnotatedRegion(
        value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: _Controls(
          controls: [
            control(
              'Theme: ${isDark ? 'dark' : 'light'}',
              () => _brightness = isDark ? Brightness.light : Brightness.dark,
            ),
            control('Density: ${density.name}', () => _density = isTouch ? MonoDensity.pointer : MonoDensity.touch),
            control('Direction: ${_direction.name}', () => _direction = isLtr ? TextDirection.rtl : TextDirection.ltr),
            control(
              'Text: ${(textSize * 100).round()} %',
              () => _textSize = _textSizes.firstWhere((size) => size > textSize, orElse: () => _textSizes.first),
            ),
            control('More contrast: ${moreContrast ? 'on' : 'off'}', () => _moreContrast = !moreContrast),
            control('Reduced motion: ${reducedMotion ? 'on' : 'off'}', () => _reducedMotion = !reducedMotion),
          ],
          child: navigator,
        ),
      ),
    );
  }
}

typedef _Control = ({String label, VoidCallback onPressed});

/// Gives the controls to each route. They are in the routes and not above the navigator, thus the navigator fills the
/// window, as in a real app.
class _Controls extends InheritedWidget {
  const _Controls({required this.controls, required super.child});

  final List<_Control> controls;

  static List<_Control> of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Controls>()!.controls;

  @override
  bool updateShouldNotify(_Controls oldWidget) => true;
}

/// The frame of each route: the controls at the top and the content below them.
class _Frame extends StatelessWidget {
  const _Frame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return ColoredBox(
      color: mono.color.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: mono.color.surface,
              border: Border(bottom: BorderSide(color: mono.color.line)),
            ),
            // The controls stay small, thus the page has space for a large text.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: SafeArea(
                bottom: false,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final control in _Controls.of(context)) _TextButton(control.label, control.onPressed),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(context: context, removeTop: true, child: child),
          ),
        ],
      ),
    );
  }
}

/// A plain text that operates as a button.
class _TextButton extends StatelessWidget {
  const _TextButton(this.label, this.onPressed, {this.size = MonoTextSize.small});

  final String label;
  final VoidCallback onPressed;
  final MonoTextSize size;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: mono.space.x4, vertical: mono.space.x2),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 1,
              heightFactor: 1,
              // The texts of the gallery are in English, also in a layout from right to left.
              child: Text(label, textDirection: TextDirection.ltr, style: galleryStyle(context, size)),
            ),
          ),
        ),
      ),
    );
  }
}

/// The first screen: the pages in their groups.
class _PageList extends StatelessWidget {
  const _PageList();

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return _Frame(
      child: ListView(
        padding:
            EdgeInsets.symmetric(vertical: mono.space.x4) +
            EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        children: [
          for (final group in GalleryGroup.values)
            if (pages.where((page) => page.group == group).toList() case final members when members.isNotEmpty) ...[
              Padding(
                padding: EdgeInsets.symmetric(horizontal: mono.space.x4, vertical: mono.space.x2),
                child: Semantics(
                  header: true,
                  child: Text(
                    group.title,
                    style: galleryStyle(context, MonoTextSize.caption, color: mono.color.fgMuted),
                  ),
                ),
              ),
              for (final page in members)
                _TextButton(page.title, () => Navigator.pushNamed(context, page.route), size: MonoTextSize.body),
            ],
        ],
      ),
    );
  }
}

/// The screen of one page.
class _PageScreen extends StatelessWidget {
  const _PageScreen(this.page);

  final GalleryPage page;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final content = Builder(builder: page.builder);
    return _Frame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _TextButton('Back', () => Navigator.pop(context)),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(page.title, style: galleryStyle(context, MonoTextSize.bodyStrong)),
                ),
              ),
            ],
          ),
          Expanded(
            child: page.fillsScreen
                ? content
                : SingleChildScrollView(
                    padding:
                        EdgeInsets.all(mono.space.x4) +
                        EdgeInsets.only(
                          bottom: MediaQuery.paddingOf(context).bottom + MediaQuery.viewInsetsOf(context).bottom,
                        ),
                    child: content,
                  ),
          ),
        ],
      ),
    );
  }
}

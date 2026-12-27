import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

/// The groups of the pages, in the order of the list.
enum GalleryGroup {
  actions('Actions'),
  inputs('Inputs'),
  display('Display'),
  media('Media'),
  feedback('Feedback'),
  overlays('Overlays'),
  navigation('Navigation'),
  data('Data'),
  screens('Screens'),
  base('Base');

  const GalleryGroup(this.title);

  final String title;
}

/// One page of the gallery. Each file in `pages/` has one page with the name `page`.
final class GalleryPage {
  const GalleryPage({required this.title, required this.group, required this.builder, this.fillsScreen = false})
    : hasOwnBar = false;

  /// A demo screen. It has its own bar, thus the gallery adds nothing.
  const GalleryPage.screen({required this.title, required this.builder})
    : group = GalleryGroup.screens,
      fillsScreen = true,
      hasOwnBar = true;

  final String title;
  final GalleryGroup group;
  final WidgetBuilder builder;

  /// True for a content that fills the screen and scrolls itself, for example an app shell. If it is false, the page has
  /// margins and it scrolls.
  final bool fillsScreen;

  /// True for a demo screen.
  final bool hasOwnBar;

  /// The name of the route, for example `/icon-button`. The command `flutter run --route=/icon-button` opens this page.
  String get route => '/${title.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-')}';
}

/// A part of a page: a title and its samples.
class GallerySection extends StatelessWidget {
  const GallerySection({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: mono.space.x8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: mono.space.x3,
        children: [
          Semantics(
            header: true,
            headingLevel: 2,
            child: Text(title, style: galleryStyle(context, MonoTextSize.title3)),
          ),
          ...children,
        ],
      ),
    );
  }
}

/// Two or more fields of a [GallerySection], one below the other, with the space between the fields of a form.
class GalleryFields extends StatelessWidget {
  const GalleryFields(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: context.mono.space.fieldGap, children: children);
}

/// The text style of [size] for the texts of the gallery.
TextStyle galleryStyle(BuildContext context, MonoTextSize size, {Color? color, bool code = false}) {
  final mono = context.mono;
  final metrics = mono.metrics(size);
  return TextStyle(
    color: color ?? mono.color.fg,
    fontFamily: code ? mono.fontFamily.code : mono.fontFamily.text,
    fontSize: metrics.fontSize,
    height: metrics.lineHeight / metrics.fontSize,
    letterSpacing: metrics.letterSpacing * metrics.fontSize,
    decoration: TextDecoration.none,
  );
}

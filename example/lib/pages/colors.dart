import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Colors',
  group: GalleryGroup.base,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.only(bottom: 24),
        child: MonoText(
          'An app uses the colors by their role. Each role has a value for the dark theme, for the light theme, and for '
          'more contrast.',
          color: MonoTextColor.secondary,
        ),
      ),
      for (final (title, colors) in _groups(context.mono.color))
        GallerySection(title: title, children: [for (final (name, color) in colors) _ColorRow(name, color)]),
    ],
  ),
);

List<(String, List<(String, Color)>)> _groups(MonoColor color) => [
  (
    'Backgrounds',
    [
      ('bg', color.bg),
      ('surface', color.surface),
      ('raised', color.raised),
      ('hover', color.hover),
      ('pressed', color.pressed),
      ('selected', color.selected),
      ('scrim', color.scrim),
    ],
  ),
  (
    'Texts',
    [
      ('fgStrong', color.fgStrong),
      ('fg', color.fg),
      ('fg2', color.fg2),
      ('fgMuted', color.fgMuted),
      ('fgFaint', color.fgFaint),
    ],
  ),
  (
    'Lines',
    [
      ('lineSubtle', color.lineSubtle),
      ('line', color.line),
      ('lineStrong', color.lineStrong),
      ('fieldLine', color.fieldLine),
      ('ring', color.ring),
    ],
  ),
  (
    'Actions',
    [
      ('primary', color.primary),
      ('primaryHover', color.primaryHover),
      ('primaryFg', color.primaryFg),
      ('accent', color.accent),
      ('accentFg', color.accentFg),
      ('accentText', color.accentText),
      ('accentSoft', color.accentSoft),
    ],
  ),
  (
    'Signals',
    [
      ('success', color.success),
      ('successText', color.successText),
      ('successSoft', color.successSoft),
      ('warning', color.warning),
      ('warningText', color.warningText),
      ('warningSoft', color.warningSoft),
      ('danger', color.danger),
      ('dangerText', color.dangerText),
      ('dangerSoft', color.dangerSoft),
      ('dangerSoftStrong', color.dangerSoftStrong),
      ('violet', color.violet),
      ('violetText', color.violetText),
      ('violetSoft', color.violetSoft),
    ],
  ),
];

/// The value of a color, for example #5E6AD2, with its opacity when it has one.
String _value(Color color) {
  String hex(double part) => (part * 255).round().toRadixString(16).padLeft(2, '0').toUpperCase();
  final opacity = color.a < 1 ? ' ${(color.a * 100).round()} %' : '';
  return '#${hex(color.r)}${hex(color.g)}${hex(color.b)}$opacity';
}

class _ColorRow extends StatelessWidget {
  const _ColorRow(this.name, this.color);

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Row(
      spacing: mono.space.x3,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: mono.color.line),
            borderRadius: BorderRadius.circular(mono.radius.md),
          ),
          child: const SizedBox.square(dimension: 44),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MonoText(name),
              MonoText(_value(color), size: MonoTextSize.small, color: MonoTextColor.muted, tabular: true),
            ],
          ),
        ),
      ],
    );
  }
}

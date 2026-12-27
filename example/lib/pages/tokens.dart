import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Tokens',
  group: GalleryGroup.base,
  builder: (context) {
    final mono = context.mono;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(
          title: 'Colors',
          children: [for (final (name, color) in _colors(mono.color)) _ColorRow(name, color)],
        ),
        GallerySection(
          title: 'Text sizes',
          children: [
            for (final size in MonoTextSize.values)
              Text(
                '${size.name} ${_numbers(mono.metrics(size))}',
                style: galleryStyle(context, size, code: size == MonoTextSize.code),
              ),
          ],
        ),
      ],
    );
  },
);

/// The font size and the line height, for example 16/24.
String _numbers(MonoTextMetrics metrics) => '${metrics.fontSize.round()}/${metrics.lineHeight.round()}';

/// The colors of the roles. An app uses only these colors.
List<(String, Color)> _colors(MonoColor color) => [
  ('bg', color.bg),
  ('surface', color.surface),
  ('raised', color.raised),
  ('hover', color.hover),
  ('pressed', color.pressed),
  ('selected', color.selected),
  ('line', color.line),
  ('lineSubtle', color.lineSubtle),
  ('lineStrong', color.lineStrong),
  ('fieldLine', color.fieldLine),
  ('ring', color.ring),
  ('scrim', color.scrim),
  ('fg', color.fg),
  ('fgStrong', color.fgStrong),
  ('fg2', color.fg2),
  ('fgMuted', color.fgMuted),
  ('fgFaint', color.fgFaint),
  ('primary', color.primary),
  ('primaryHover', color.primaryHover),
  ('primaryFg', color.primaryFg),
  ('accent', color.accent),
  ('accentFg', color.accentFg),
  ('accentText', color.accentText),
  ('accentSoft', color.accentSoft),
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
];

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
            borderRadius: BorderRadius.circular(mono.radius.sm),
          ),
          child: const SizedBox.square(dimension: 40),
        ),
        Expanded(child: Text(name, style: galleryStyle(context, MonoTextSize.code, code: true))),
      ],
    );
  }
}

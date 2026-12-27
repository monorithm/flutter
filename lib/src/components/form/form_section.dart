import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/group_name.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// A group of fields with a title in a `MonoForm`.
class MonoFormSection extends StatelessWidget {
  /// Makes a section with the name [title].
  const MonoFormSection({
    super.key,
    required this.title,
    this.description,
    this.headingLevel = 2,
    required this.children,
  }) : assert(headingLevel >= 1 && headingLevel <= 6, 'A heading has a level from 1 to 6.');

  /// The name of the section.
  final String title;

  /// One line that tells why the app needs the data.
  final String? description;

  /// The level of the title in the headings of the screen, from 1 to 6.
  final int headingLevel;

  /// The fields.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final description = this.description;
    final isFirst = context.dependOnInheritedWidgetOfExactType<_Place>()?.isFirst ?? true;
    return Padding(
      padding: EdgeInsets.only(top: isFirst ? 0 : mono.space.x8 - mono.space.fieldGap),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: shownBefore(title),
        // A screen reader reads the description with the name of the group.
        hint: shownBefore(description),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: mono.space.fieldGap,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: FormGeometry(mono).textGap,
              children: [
                Semantics(
                  container: true,
                  header: true,
                  headingLevel: headingLevel,
                  child: DirectedText(
                    title,
                    style: textStyleOf(
                      context,
                      MonoTextSize.title3,
                      color: mono.color.fgStrong,
                      weight: mono.fontWeight.strong,
                    ),
                    textScaler: titleScalerOf(context),
                  ),
                ),
                if (description != null)
                  ExcludeSemantics(
                    excluding: !stopsAtGroups,
                    child: DirectedText(
                      description,
                      style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted),
                    ),
                  ),
              ],
            ),
            FieldColumn(children: children),
          ],
        ),
      ),
    );
  }
}

/// The fields of a form or of a section, with the gap of the density.
class FieldColumn extends StatelessWidget {
  /// Puts [children] in one column.
  const FieldColumn({super.key, required this.children});

  /// The fields and the sections.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: context.mono.space.fieldGap,
    children: [
      for (final (index, child) in children.indexed)
        _Place(key: child.key == null ? null : ValueKey(child.key), isFirst: index == 0, child: child),
    ],
  );
}

/// Tells a section if it is the first part of its column. A section can be in a different widget of the app.
class _Place extends InheritedWidget {
  const _Place({super.key, required this.isFirst, required super.child});

  final bool isFirst;

  @override
  bool updateShouldNotify(_Place oldWidget) => isFirst != oldWidget.isFirst;
}

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/fit_row.dart';
import '../../base/shell_scope.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../text/text.dart';

/// The head of a page: the title, one line of text, and the actions of the page. Give it to `MonoPageBody.head`, thus the page
/// makes the space below it.
///
/// The actions are at the end side. On a phone, and when they leave too little width for the title, they are below the text.
class MonoPageHead extends StatelessWidget {
  /// Makes the head.
  const MonoPageHead({
    super.key,
    required this.title,
    this.text,
    this.actions = const [],
    this.headingLevel = 1,
    this.titleInBar,
  }) : assert(headingLevel == 1 || headingLevel == 2, 'The title of a page has the level 1 or 2.');

  /// The name of the page.
  final String title;

  /// One line of text: what the page shows.
  final String? text;

  /// The actions of the page: buttons and menus, for example Export, or a `MonoChip.menu` with the period.
  ///
  /// A field with a label, for example a `MonoDateRangePicker`, goes below the head: it takes the full width, and its label is
  /// above it.
  final List<Widget> actions;

  /// The level of the title. Use 2 when the main heading is in a different part of the content.
  final int headingLevel;

  /// True when an app bar above this page shows the title on a phone. The title then does not show two times. Null: the app
  /// shell tells it for its own app bar.
  final bool? titleInBar;

  bool _hasTitleIn(BuildContext context) =>
      MonoWindow.of(context).layout != MonoLayout.phone ||
      !(titleInBar ?? PageBarScope.maybeOf(context)?.hasTitle ?? false);

  /// True when the head shows something in the window of [context]: on a phone, the app bar can have its title.
  bool showsIn(BuildContext context) => text != null || actions.isNotEmpty || _hasTitleIn(context);

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = AppShellGeometry(mono);
    final isPhone = MonoWindow.of(context).layout == MonoLayout.phone;
    final hasTitle = _hasTitleIn(context);
    final text = this.text;
    // With only a title in the app bar, no line stays at the top of the content.
    if (!hasTitle && text == null && actions.isEmpty) return const SizedBox.shrink();
    final texts = hasTitle || text != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: geometry.pageHeadGap,
            children: [
              if (hasTitle)
                Semantics(
                  container: true,
                  header: true,
                  headingLevel: headingLevel,
                  // Android reads the name of a new page. iOS reads the heading.
                  namesRoute: switch (defaultTargetPlatform) {
                    TargetPlatform.iOS || TargetPlatform.macOS => null,
                    _ when headingLevel == 1 => true,
                    _ => null,
                  },
                  child: MonoText(title, size: MonoTextSize.title1),
                ),
              if (text != null) MonoText(text, color: MonoTextColor.secondary),
            ],
          )
        : null;
    final buttons = actions.isEmpty
        ? null
        : Wrap(
            spacing: geometry.pageHeadActionsGap,
            runSpacing: geometry.pageHeadActionsGap,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: mono.color.lineSubtle, width: geometry.pageHeadLine),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: geometry.pageHeadPaddingEnd + geometry.pageHeadLine),
        child: isPhone || texts == null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: geometry.pageHeadColumnGap,
                children: [?texts, ?buttons],
              )
            : FitRow(
                text: texts,
                textNeedsThird: true,
                end: buttons,
                gap: geometry.pageHeadColumnGap,
                runGap: geometry.pageHeadColumnGap,
                minTextWidth: textFactorOf(context) * geometry.pageHeadTextMinWidth,
                crossAxisAlignment: CrossAxisAlignment.start,
              ),
      ),
    );
  }
}

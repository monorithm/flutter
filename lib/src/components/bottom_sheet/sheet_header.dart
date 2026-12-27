import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/tokens.g.dart';
import '../icon_button/icon_button.dart';

/// The header of a sheet: the title and the count at the start side, and the close button at the end side.
class SheetHeader extends StatelessWidget {
  /// Shows [title].
  const SheetHeader({
    super.key,
    required this.title,
    this.count,
    this.titleNode,
    this.closeLabel,
    this.onClose,
    this.below,
  });

  /// The name of the sheet.
  final String title;

  /// The number of items.
  final int? count;

  /// The focus of the title. Tab goes past it.
  final FocusNode? titleNode;

  /// The name of the close button.
  final String? closeLabel;

  /// The action of the close button. Null shows no button.
  final VoidCallback? onClose;

  /// A part below the title that does not scroll, for example a search field.
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final gap = mono.space.x2;
    Widget name = DirectedText(
      title,
      style: textStyleOf(context, MonoTextSize.title3, weight: mono.fontWeight.strong, color: mono.color.fgStrong),
      textScaler: titleScalerOf(context),
    );
    if (titleNode != null) name = Focus(focusNode: titleNode, skipTraversal: true, child: name);
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(horizontal: mono.space.x4, vertical: gap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(child: Semantics(header: true, headingLevel: 2, child: name)),
                    if (count case final count?) ...[
                      SizedBox(width: gap),
                      Text(
                        MonoFormats.of(context).number(count),
                        style: textStyleOf(context, MonoTextSize.body, color: mono.color.fgMuted),
                      ),
                    ],
                  ],
                ),
              ),
              if (onClose != null) ...[
                SizedBox(width: gap),
                MonoIconButton(
                  // Thus find.closeButton() of a test finds it.
                  key: StandardComponentType.closeButton.key,
                  label: closeLabel ?? MonoLocalizations.of(context).bottomSheetClose,
                  icon: const MonoIcon(MonoIcons.close),
                  onPressed: onClose,
                ),
              ],
            ],
          ),
          if (below case final below?)
            Padding(
              padding: EdgeInsetsDirectional.only(top: gap),
              child: below,
            ),
        ],
      ),
    );
  }
}

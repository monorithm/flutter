import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/focus_spot.dart';
import '../../base/text_style.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import 'pagination_pages.dart';

/// The count and Load more at the end of a list. Nothing loads with no action of the user, thus the footer stays reachable.
class PaginationMore extends StatelessWidget {
  /// Makes the part.
  const PaginationMore({
    super.key,
    required this.count,
    required this.isDone,
    required this.loading,
    required this.loadingLabel,
    required this.onLoadMore,
    required this.nodeOf,
  });

  /// The text of the count.
  final String count;

  /// True when all the items show.
  final bool isDone;

  /// True while the items load.
  final bool loading;

  /// The activity for a screen reader.
  final String? loadingLabel;

  /// Adds items.
  final VoidCallback? onLoadMore;

  /// The node of a part.
  final FocusNode Function(PagePart part) nodeOf;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = PaginationGeometry(mono);
    final words = MonoLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.all(geometry.morePadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: geometry.moreGap,
        children: [
          Center(
            child: FocusSpot(
              focusNode: nodeOf(PagePart.count),
              radius: mono.radius.sm,
              label: count,
              child: DirectedText(
                count,
                align: TextAlign.center,
                style: textStyleOf(
                  context,
                  MonoTextSize.caption,
                  color: mono.color.fgMuted,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ),
          ),
          if (!isDone)
            Center(
              child: MonoButton(
                variant: MonoButtonVariant.outline,
                focusNode: nodeOf(PagePart.more),
                loading: loading,
                loadingLabel: loadingLabel ?? words.paginationLoading,
                onPressed: onLoadMore,
                child: Text(words.paginationLoadMore),
              ),
            ),
        ],
      ),
    );
  }
}

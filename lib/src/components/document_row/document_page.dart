import 'package:flutter/widgets.dart';

import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// A small sheet of paper with the type of a file, for example PDF. Its fold is always at the top right corner.
class DocumentPage extends StatelessWidget {
  /// Shows the first four letters of [type].
  const DocumentPage({super.key, required this.type, this.hasProblem = false});

  /// The type.
  final String type;

  /// True shows the type in the danger color.
  final bool hasProblem;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = DocumentRowGeometry(mono);
    // The page does not grow, thus its text stops at the size that shows four letters.
    final scaled = MediaQuery.textScalerOf(context).scale(geometry.pageTextSize);
    final size = scaled > geometry.pageTextMaxSize ? geometry.pageTextMaxSize : scaled;
    return ExcludeSemantics(
      child: SizedBox(
        width: geometry.pageWidth,
        height: geometry.pageHeight,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(mono.radius.sm),
          child: ColoredBox(
            color: color.selected,
            child: Stack(
              children: [
                // ignore-rule: the fold is at the right in each language, as on a sheet of paper
                Positioned(
                  top: 0,
                  right: 0,
                  width: geometry.pageFold,
                  height: geometry.pageFold,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color.lineStrong,
                      // ignore-rule: the corner of the fold
                      borderRadius: BorderRadius.only(bottomLeft: Radius.circular(geometry.pageFoldRadius)),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: geometry.pageTextBottom,
                  // Four letters of some scripts are wider than the page. They become smaller, and no letter is cut.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomCenter,
                    child: Text(
                      type.characters.take(4).toString(),
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: textStyleOf(
                        context,
                        MonoTextSize.caption,
                        code: true,
                        weight: mono.fontWeight.strong,
                        color: hasProblem ? color.dangerText : color.fg2,
                      ).copyWith(fontSize: size, height: 1),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

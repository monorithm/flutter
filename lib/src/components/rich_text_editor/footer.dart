import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'editor_model.dart';
import 'texts.dart';

/// The formats of the selection in words, and the number of the characters that the reader sees.
class EditorFooter extends StatelessWidget {
  /// Shows the count of [model].
  const EditorFooter({super.key, required this.model, required this.texts, this.limit, this.showsFormats = true});

  /// The text.
  final EditorModel model;

  /// The words.
  final EditorTexts texts;

  /// The largest number of characters.
  final int? limit;

  /// False while the user is not in the text, and for the text of a phone.
  final bool showsFormats;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      final mono = context.mono;
      final style = textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted, tabular: true);
      final isOver = limit != null && model.count > limit!;
      return FitRow(
        gap: RichTextEditorGeometry(mono).footerGap,
        endAlignment: AlignmentDirectional.centerEnd,
        // The buttons tell the formats to a screen reader.
        text: showsFormats && model.value.isActive
            ? ExcludeSemantics(child: DirectedText(texts.formats(model.formats), style: style))
            : const SizedBox.shrink(),
        // The text has the direction of its words, also when it starts with a number in a right-to-left page.
        end: DirectedText(
          texts.count(context, model.count, limit),
          style: isOver ? style.copyWith(color: mono.color.dangerText) : style,
        ),
      );
    },
  );
}

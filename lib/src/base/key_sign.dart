import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/geometry.g.dart';
import '../tokens/tokens.g.dart';
import 'text_style.dart';

/// The key cap of a key or of a shortcut, for example in a menu. It has a line at its bottom edge, and it grows with its text.
class KeySign extends StatelessWidget {
  /// Shows [keys], for example `['mod', 'K']`. The name `mod` is the command key on Apple platforms, else the control key.
  const KeySign(this.keys, {super.key, this.semanticLabel});

  /// The keys in their sequence.
  final List<String> keys;

  /// The keys in words for a screen reader. Null: a screen reader does not read the sign.
  final String? semanticLabel;

  static bool get _isApple =>
      defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;

  static String _show(String key) => switch (key) {
    'mod' => _isApple ? '\u2318' : 'Ctrl',
    'shift' => _isApple ? '\u21e7' : 'Shift',
    'alt' => _isApple ? '\u2325' : 'Alt',
    'enter' => '\u21b5',
    _ => key,
  };

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = MenuGeometry(mono);
    final sign = Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: mono.space.x05,
        children: [
          for (final key in keys)
            DecoratedBox(
              decoration: BoxDecoration(
                color: mono.color.selected,
                borderRadius: BorderRadius.circular(geometry.shortcutRadius),
                border: Border(
                  bottom: BorderSide(color: mono.color.lineStrong, width: geometry.shortcutLine),
                ),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: geometry.shortcutMinWidth, minHeight: geometry.shortcutHeight),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: geometry.shortcutPadding),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      _show(key),
                      style: textStyleOf(
                        context,
                        MonoTextSize.micro,
                        color: mono.color.fg2,
                        code: true,
                      ).copyWith(fontSize: geometry.shortcutText),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    final label = semanticLabel;
    return label == null ? ExcludeSemantics(child: sign) : Semantics(label: label, excludeSemantics: true, child: sign);
  }
}

import 'package:flutter/widgets.dart';

import '../../base/focus_ring.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The first Tab stop of an app shell: a link that goes to the content. It shows only while it has the focus.
class SkipLink extends StatefulWidget {
  /// Makes the link.
  const SkipLink({super.key, required this.label, required this.onPressed});

  /// The text. The default comes from the words.
  final String? label;

  /// Moves the focus to the content.
  final VoidCallback onPressed;

  @override
  State<SkipLink> createState() => _SkipLinkState();
}

class _SkipLinkState extends State<SkipLink> {
  bool _shows = false;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    // It is for a keyboard. The screen reader of a phone goes to the content with its own gestures.
    return ExcludeSemantics(
      excluding: !_shows,
      child: IgnorePointer(
        ignoring: !_shows,
        child: Opacity(
          opacity: _shows ? 1 : 0,
          child: Pressable(
            source: 'app-shell',
            role: PressRole.link,
            moment: null,
            target: false,
            onPressed: widget.onPressed,
            onFocusChange: (hasFocus) => setState(() => _shows = hasFocus),
            builder: (context, state) => FocusRing(
              show: state.ring,
              radius: mono.radius.md,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: mono.color.primary,
                  borderRadius: BorderRadius.circular(mono.radius.md),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: mono.size.controlMd),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppShellGeometry(mono).skipPadding),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Text(
                        widget.label ?? MonoLocalizations.of(context).appShellSkip,
                        style: textStyleOf(
                          context,
                          MonoTextSize.body,
                          color: mono.color.primaryFg,
                          weight: mono.fontWeight.strong,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../avatar/avatar.dart';
import 'app_bar.dart';

/// The control that changes the account, in a [MonoAppBar.account]: the avatar and the name of the current account. It opens
/// a sheet or a popover with the accounts.
class MonoAppBarSwitcher extends StatelessWidget {
  /// Makes the control. A null [onPressed] disables it.
  const MonoAppBarSwitcher({
    super.key,
    required this.name,
    required this.onPressed,
    this.image,
    this.kind = MonoAvatarKind.organization,
    this.switchLabel,
    this.focusNode,
    this.autofocus = false,
  });

  /// The name of the current account. A long name ends with an ellipsis. It also gives the initials of the avatar.
  final String name;

  /// Opens the list of the accounts. The moment press comes first.
  final VoidCallback? onPressed;

  /// The photo or the logo.
  final ImageProvider? image;

  /// The form of the avatar.
  final MonoAvatarKind kind;

  /// The name for a screen reader, from the name of the account. The default gives "Switch account, current account Sample
  /// shop".
  final String Function(String name)? switchLabel;

  /// The focus of the control.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = AppBarGeometry(mono);
    final outset = geometry.switcherFillOutset;
    return Pressable(
      source: 'app-bar',
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      label: (switchLabel ?? MonoLocalizations.of(context).appBarSwitch)(name),
      builder: (context, state) => FocusRing(
        show: state.ring,
        radius: mono.radius.md,
        child: SmoothOpacity(
          opacity: state.enabled ? 1 : mono.opacity.disabled,
          child: Stack(
            // The content starts at the margin of the page, thus the fill goes out of the control.
            clipBehavior: Clip.none,
            alignment: AlignmentDirectional.centerStart,
            children: [
              PositionedDirectional(
                start: -outset,
                end: -outset,
                top: 0,
                bottom: 0,
                child: SmoothBox(
                  decoration: BoxDecoration(
                    color: state.pressed
                        ? mono.color.pressed
                        : state.hovered
                        ? mono.color.hover
                        : mono.color.hover.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(mono.radius.md),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: mono.size.targetMin),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: geometry.switcherGap,
                  children: [
                    MonoAvatar(name: name, image: image, kind: kind, size: MonoAvatarSize.sm, decorative: true),
                    Flexible(
                      child: DirectedText(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textStyleOf(context, MonoTextSize.body, weight: mono.fontWeight.strong),
                      ),
                    ),
                    MonoIcon(MonoIcons.chevron, size: geometry.switcherChevronSize, color: mono.color.fgMuted),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

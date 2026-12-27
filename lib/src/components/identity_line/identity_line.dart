import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../avatar/avatar.dart';
import 'name_and_handle.dart';
import 'verified_name.dart';

/// The layout of an identity line.
enum MonoIdentityLineVariant {
  /// The name and the handle on one line, with a small avatar.
  inline,

  /// The handle below the name, with a larger avatar.
  stacked,
}

/// A person or an organization: the avatar, the name, and the handle, for example in the line of a seller.
///
/// ```dart
/// MonoIdentityLine(name: 'Sample shop', handle: '@sampleshop', kind: MonoAvatarKind.organization, verified: true)
/// ```
class MonoIdentityLine extends StatelessWidget {
  /// Makes the line. With [onPressed], the full line is one link.
  const MonoIdentityLine({
    super.key,
    required this.name,
    this.handle,
    this.image,
    this.kind = MonoAvatarKind.person,
    this.variant = MonoIdentityLineVariant.inline,
    this.verified = false,
    this.verifiedLabel,
    this.onPressed,
    this.focusNode,
    this.autofocus = false,
  });

  /// The name. It is never cut: a long name goes to a second line.
  final String name;

  /// The handle, or a short text, for example "24 members". A long handle ends with an ellipsis, and it goes away before the
  /// name gets a second line.
  final String? handle;

  /// The photo of the avatar.
  final ImageProvider? image;

  /// A person or an organization.
  final MonoAvatarKind kind;

  /// The layout.
  final MonoIdentityLineVariant variant;

  /// True shows the verified sign after the last word of the name.
  final bool verified;

  /// The meaning of the verified sign for a screen reader, for example "Verified seller". The default is "Verified account".
  final String? verifiedLabel;

  /// Opens the page of the person. Null makes a line that is only a text.
  final VoidCallback? onPressed;

  /// The focus of the link.
  final FocusNode? focusNode;

  /// True gives the focus to the link when it comes on the page.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final label = joinSpoken(context, [
      name,
      if (verified) verifiedLabel ?? MonoLocalizations.of(context).identityLineVerified,
      handle,
    ]);
    if (onPressed == null) {
      return Semantics(label: label, excludeSemantics: true, child: _line(context, hovered: false));
    }
    return Pressable(
      source: 'identity-line',
      role: PressRole.link,
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      label: label,
      targetAlignment: AlignmentDirectional.centerStart,
      builder: (context, state) => FocusRing(
        show: state.ring,
        radius: context.mono.radius.sm,
        child: _line(context, hovered: state.hovered),
      ),
    );
  }

  Widget _line(BuildContext context, {required bool hovered}) {
    final mono = context.mono;
    final geometry = IdentityLineGeometry(mono);
    final isInline = variant == MonoIdentityLineVariant.inline;
    final title = VerifiedName(name: name, verified: verified, underlined: hovered);
    final handle = this.handle ?? '';
    final detail = handle.isEmpty
        ? null
        : DirectedText(
            handle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted),
          );
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: isInline ? geometry.gap : geometry.stackedGap,
      children: [
        _NoBaseline(
          child: MonoAvatar(
            name: name,
            image: image,
            kind: kind,
            size: isInline ? MonoAvatarSize.xs : MonoAvatarSize.md,
            decorative: true,
          ),
        ),
        Flexible(
          child: isInline
              ? NameAndHandle(name: title, handle: detail, gap: geometry.gap)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: geometry.textGap,
                  children: [title, ?detail],
                ),
        ),
      ],
    );
  }
}

/// Hides the baseline of [child]. Thus the baseline of the line is the one of the name, and not of the initials.
class _NoBaseline extends SingleChildRenderObjectWidget {
  const _NoBaseline({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderNoBaseline();
}

class _RenderNoBaseline extends RenderProxyBox {
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => null;

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) => null;
}

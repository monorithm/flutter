import 'package:flutter/widgets.dart';

import '../../base/image_states.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The kind of an avatar.
enum MonoAvatarKind {
  /// Round.
  person,

  /// A rounded square.
  organization,
}

/// The size of an avatar.
enum MonoAvatarSize {
  /// 24 px.
  xs,

  /// 32 px.
  sm,

  /// 40 px.
  md,

  /// 56 px.
  lg,
}

/// The photo or the initials of a person or of an organization. It is not a control.
class MonoAvatar extends StatelessWidget {
  /// Shows [image], or the initials of [name] while it loads and when it does not load.
  const MonoAvatar({
    super.key,
    required this.name,
    this.image,
    this.kind = MonoAvatarKind.person,
    this.size = MonoAvatarSize.md,
    this.decorative = false,
  });

  /// The name. It is the name for a screen reader, and it gives the initials.
  final String name;

  /// The photo, with the ratio 1 : 1.
  final ImageProvider? image;

  /// A person or an organization.
  final MonoAvatarKind kind;

  /// The size.
  final MonoAvatarSize size;

  /// True when the name is on the screen next to the avatar. A screen reader then reads the name one time.
  final bool decorative;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = AvatarGeometry(mono);
    final (side, text, limit, square) = switch (size) {
      MonoAvatarSize.xs => (
        mono.size.avatarXs,
        geometry.xsInitialsSize,
        geometry.xsInitialsMaxSize,
        geometry.xsOrganizationRadius,
      ),
      MonoAvatarSize.sm => (
        mono.size.avatarSm,
        geometry.smInitialsSize,
        geometry.smInitialsMaxSize,
        geometry.smOrganizationRadius,
      ),
      MonoAvatarSize.md => (
        mono.size.avatarMd,
        geometry.mdInitialsSize,
        geometry.mdInitialsMaxSize,
        geometry.mdOrganizationRadius,
      ),
      MonoAvatarSize.lg => (
        mono.size.avatarLg,
        geometry.lgInitialsSize,
        geometry.lgInitialsMaxSize,
        geometry.lgOrganizationRadius,
      ),
    };
    final corners = BorderRadius.circular(kind == MonoAvatarKind.person ? side / 2 : square);
    final initials = Center(
      child: Text(
        avatarInitials(name),
        textScaler: fixedScalerOf(context, fontSize: text, maxSize: limit),
        style: textStyleOf(
          context,
          MonoTextSize.caption,
          color: mono.color.fg2,
          weight: mono.fontWeight.strong,
        ).copyWith(fontSize: text, height: 1, letterSpacing: geometry.initialsTracking),
      ),
    );
    return Semantics(
      image: !decorative,
      label: decorative ? null : name,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: side,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: corners,
            border: Border.all(color: mono.color.avatarRing, width: geometry.ring),
          ),
          child: ClipRRect(
            borderRadius: corners,
            child: ColoredBox(
              color: mono.color.selected,
              child: image == null ? initials : ImageStates(image: image, placeholder: (context, state) => initials),
            ),
          ),
        ),
      ),
    );
  }
}

/// The first letter of the first word and of the last word of [name], as capitals. "Ama Mensah" gives "AM".
String avatarInitials(String name) {
  final letters = [for (final word in name.trim().split(RegExp(r'\s+'))) ?_initial(word)];
  return switch (letters) {
    [] => '',
    [final only] => only,
    [final first, ..., final last] => '$first$last',
  };
}

final RegExp _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);

String? _initial(String word) {
  for (final character in word.characters) {
    if (_letter.hasMatch(character)) return character.toUpperCase();
  }
  return null;
}

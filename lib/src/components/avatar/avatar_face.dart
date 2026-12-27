import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/image_states.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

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

/// The sizes of an avatar, from its contract.
@immutable
final class AvatarSizes {
  /// The sizes of [size].
  factory AvatarSizes(MonoTokens mono, MonoAvatarSize size) {
    final geometry = AvatarGeometry(mono);
    return switch (size) {
      MonoAvatarSize.xs => AvatarSizes._(
        side: mono.size.avatarXs,
        square: geometry.xsOrganizationRadius,
        initials: geometry.xsInitialsSize,
        initialsLimit: geometry.xsInitialsMaxSize,
        longCount: geometry.xsCountMaxSize,
      ),
      MonoAvatarSize.sm => AvatarSizes._(
        side: mono.size.avatarSm,
        square: geometry.smOrganizationRadius,
        initials: geometry.smInitialsSize,
        initialsLimit: geometry.smInitialsMaxSize,
        longCount: geometry.smCountMaxSize,
      ),
      MonoAvatarSize.md => AvatarSizes._(
        side: mono.size.avatarMd,
        square: geometry.mdOrganizationRadius,
        initials: geometry.mdInitialsSize,
        initialsLimit: geometry.mdInitialsMaxSize,
        longCount: geometry.mdCountMaxSize,
      ),
      MonoAvatarSize.lg => AvatarSizes._(
        side: mono.size.avatarLg,
        square: geometry.lgOrganizationRadius,
        initials: geometry.lgInitialsSize,
        initialsLimit: geometry.lgInitialsMaxSize,
        longCount: geometry.lgCountMaxSize,
      ),
    };
  }

  const AvatarSizes._({
    required this.side,
    required this.square,
    required this.initials,
    required this.initialsLimit,
    required this.longCount,
  });

  /// The width and the height.
  final double side;

  /// The radius of an organization.
  final double square;

  /// The size of the initials.
  final double initials;

  /// The largest size of the initials.
  final double initialsLimit;

  /// The largest size of a count with three digits or more.
  final double longCount;
}

/// The photo, the initials, or the count in the shape of an avatar, with no semantics.
class AvatarFace extends StatelessWidget {
  /// Shows [image] in a shape with [corners], or [text].
  const AvatarFace({
    super.key,
    required this.side,
    required this.corners,
    required this.text,
    required this.textSize,
    required this.textLimit,
    required this.fill,
    this.ring,
    this.image,
  });

  /// The width and the height.
  final double side;

  /// The corners.
  final BorderRadius corners;

  /// The initials or the count.
  final String text;

  /// The size of [text].
  final double textSize;

  /// The largest size of [text], because the avatar does not grow with the text size of the user.
  final double textLimit;

  /// The color below the text.
  final Color fill;

  /// A ring on the edge, above the photo.
  final BoxBorder? ring;

  /// The photo.
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final label = Center(
      child: ConstrainedBox(
        // The width of the circle at the top edge and at the bottom edge of the text. A longer text becomes smaller.
        constraints: BoxConstraints(maxWidth: math.sqrt(side * side - textLimit * textLimit)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: DirectedText(
            text,
            maxLines: 1,
            textScaler: fixedScalerOf(context, fontSize: math.min(textSize, textLimit), maxSize: textLimit),
            style: textStyleOf(context, MonoTextSize.caption, color: mono.color.fg2, weight: mono.fontWeight.strong)
                .copyWith(
                  fontSize: math.min(textSize, textLimit),
                  height: 1,
                  letterSpacing: AvatarGeometry(mono).initialsTracking,
                ),
          ),
        ),
      ),
    );
    return SizedBox.square(
      dimension: side,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(borderRadius: corners, border: ring),
        child: ClipRRect(
          borderRadius: corners,
          child: ColoredBox(
            color: fill,
            child: image == null ? label : ImageStates(image: image, placeholder: (context, state) => label),
          ),
        ),
      ),
    );
  }
}

/// The first letter of the first word and of the last word of [name], as capitals. "Sam Rivera" gives "SR".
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

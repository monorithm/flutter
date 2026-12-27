import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/press_scale.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'avatar_face.dart';

export 'avatar_face.dart' show MonoAvatarSize;

/// The kind of an avatar. Its shape tells it, not a color.
enum MonoAvatarKind {
  /// Round.
  person,

  /// A rounded square.
  organization,
}

/// The photo or the initials of a person or of an organization. It is not a control.
///
/// Next to a text with the name, the avatar is [decorative], thus a screen reader reads the name one time:
///
/// ```dart
/// MonoListRow.link(
///   start: const MonoAvatar(name: 'Sam Rivera', decorative: true),
///   title: 'Sam Rivera',
///   onPressed: openCustomer,
/// )
/// ```
///
/// For the avatar that opens the account menu, use [MonoAvatarButton]. For an avatar with a name and a handle, use a
/// `MonoIdentityLine`.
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

  /// The photo, with the ratio 1 : 1. A thumbnail with a width of 160 px is sufficient.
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
    final sizes = AvatarSizes(mono, size);
    return Semantics(
      image: !decorative,
      label: decorative ? null : name,
      excludeSemantics: true,
      child: AvatarFace(
        side: sizes.side,
        corners: _corners(kind, sizes),
        text: avatarInitials(name),
        textSize: sizes.initials,
        textLimit: sizes.initialsLimit,
        fill: mono.color.selected,
        ring: Border.all(color: mono.color.avatarRing, width: AvatarGeometry(mono).ring),
        image: image,
      ),
    );
  }
}

BorderRadius _corners(MonoAvatarKind kind, AvatarSizes sizes) =>
    BorderRadius.circular(kind == MonoAvatarKind.person ? sizes.side / 2 : sizes.square);

/// One person of a [MonoAvatarGroup].
@immutable
final class MonoAvatarItem {
  /// A person with a [name].
  const MonoAvatarItem({required this.name, this.image});

  /// The name. It is a part of the name of the group, and it gives the initials.
  final String name;

  /// The photo.
  final ImageProvider? image;

  @override
  bool operator ==(Object other) => other is MonoAvatarItem && other.name == name && other.image == image;

  @override
  int get hashCode => Object.hash(name, image);
}

/// Three avatars or less that overlap, then the count of the other persons.
///
/// A screen reader gets one image, with the names and the count: "Sam, Alex, Robin, and 3 more followers".
class MonoAvatarGroup extends StatelessWidget {
  /// Shows the first three of [items].
  const MonoAvatarGroup({
    super.key,
    required this.items,
    this.total,
    this.noun,
    this.kind = MonoAvatarKind.person,
    this.size = MonoAvatarSize.md,
    this.semanticLabel,
  });

  static const int _limit = 3;

  /// The persons, in sequence.
  final List<MonoAvatarItem> items;

  /// The number of all the persons, also of those that [items] does not have. The default is the length of [items].
  final int? total;

  /// What the persons are, for the name of the group, for example "followers".
  final String? noun;

  /// Persons or organizations.
  final MonoAvatarKind kind;

  /// The size of each item.
  final MonoAvatarSize size;

  /// A different name for a screen reader.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = AvatarGeometry(mono);
    final sizes = AvatarSizes(mono, size);
    final corners = _corners(kind, sizes);
    final shown = items.take(_limit).toList();
    final more = math.max(0, (total ?? items.length) - shown.length);
    final formats = MonoFormats.of(context);
    final words = MonoLocalizations.of(context);
    final full = formats.number(more);
    final noun = this.noun;
    final name =
        semanticLabel ??
        formats.list([
          for (final item in shown) item.name,
          if (more > 0) noun == null ? words.avatarMore(full, more) : words.avatarMoreOf(full, more, noun),
        ]);
    final faces = [
      for (final item in shown)
        AvatarFace(
          side: sizes.side,
          corners: corners,
          text: avatarInitials(item.name),
          textSize: sizes.initials,
          textLimit: sizes.initialsLimit,
          fill: mono.color.selected,
          image: item.image,
        ),
      if (more > 0)
        AvatarFace(
          side: sizes.side,
          corners: corners,
          // The plus sign stays before the number, also in a layout from right to left.
          text: '\u2066+${more < 1000 ? full : formats.compact(more)}\u2069',
          textSize: sizes.initials,
          textLimit: more > 99 ? sizes.longCount : sizes.initialsLimit,
          fill: mono.color.pressed,
        ),
    ];
    final step = sizes.side - geometry.groupOverlap;
    return Semantics(
      image: true,
      label: name,
      excludeSemantics: true,
      child: SizedBox(
        width: faces.isEmpty ? 0 : sizes.side + step * (faces.length - 1),
        height: sizes.side,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (index, face) in faces.indexed)
              PositionedDirectional(
                start: step * index,
                top: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: corners,
                    border: Border.all(
                      color: mono.color.surface,
                      width: geometry.groupRing,
                      strokeAlign: BorderSide.strokeAlignOutside,
                    ),
                  ),
                  child: face,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The button with the avatar of the user. It opens the account menu, 4 px from the button. On a phone, it opens a bottom
/// sheet.
///
/// Put it at the end of the header, after the search button.
class MonoAvatarButton extends StatelessWidget {
  /// Makes the button. A null [onPressed] disables it.
  const MonoAvatarButton({
    super.key,
    required this.name,
    this.image,
    required this.onPressed,
    this.expanded = false,
    this.disabledReason,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
  });

  /// The name of the user. It gives the initials. It is not the name of the button.
  final String name;

  /// The photo.
  final ImageProvider? image;

  /// Opens the menu.
  final VoidCallback? onPressed;

  /// True while the menu is open.
  final bool expanded;

  /// The cause of the disabled state, for a screen reader.
  final String? disabledReason;

  /// The focus of the button.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  /// A different name of the button. The default is "Account".
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = AvatarGeometry(mono);
    final side = mono.size.controlMd;
    final corners = BorderRadius.circular(side / 2);
    return Pressable(
      source: 'avatar',
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      label: semanticLabel ?? MonoLocalizations.of(context).avatarAccount,
      value: spokenOpen(context, open: expanded),
      hint: onPressed == null ? joinSpoken(context, [disabledReason]) : null,
      expanded: expanded,
      builder: (context, state) => PressScale(
        pressed: state.pressed,
        scale: mono.scale.pressIcon,
        child: SmoothOpacity(
          opacity: state.enabled ? 1 : mono.opacity.disabled,
          child: FocusRing(
            show: state.ring,
            radius: side / 2,
            child: SmoothBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: corners,
                border: Border.all(
                  color: state.hovered ? mono.color.lineStrong : mono.color.avatarRing,
                  width: geometry.buttonRing,
                ),
              ),
              child: AvatarFace(
                side: side,
                corners: corners,
                text: avatarInitials(name),
                textSize: mono.fontSize.caption,
                textLimit: geometry.buttonInitialsMaxSize,
                fill: mono.color.bg,
                image: image,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

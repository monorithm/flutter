import 'dart:ui' show DisplayFeatureType;

import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';

/// The layout of a window, from its width.
enum MonoLayout {
  /// Less than 768 px: one column, a tab bar at the bottom.
  phone,

  /// From 768 px: a navigation rail.
  tablet,

  /// From 1024 px: a sidebar.
  desktop,
}

/// The window at a place of the tree: its layout, its form, and its fold.
@immutable
final class MonoWindow {
  const MonoWindow._(this.size, this._mono, this.hinge);

  /// The window of [context].
  factory MonoWindow.of(BuildContext context) {
    Rect? hinge;
    for (final feature in MediaQuery.displayFeaturesOf(context)) {
      final parts = feature.type == DisplayFeatureType.hinge || feature.type == DisplayFeatureType.fold;
      if (parts && feature.bounds.shortestSide >= 0 && feature.bounds.longestSide > 0) hinge = feature.bounds;
    }
    return MonoWindow._(MediaQuery.sizeOf(context), context.mono, hinge);
  }

  /// The size in logical pixels.
  final Size size;

  /// The fold or the hinge of a foldable, or null. No content goes across it.
  final Rect? hinge;

  final MonoTokens _mono;

  /// The layout for a width, for example the width of a part of the window.
  static MonoLayout layoutFor(double width, MonoTokens mono) => width < mono.breakpoint.tablet
      ? MonoLayout.phone
      : width < mono.breakpoint.desktop
      ? MonoLayout.tablet
      : MonoLayout.desktop;

  /// The layout from the width. A phone in landscape can have the layout of a tablet.
  MonoLayout get layout => layoutFor(size.width, _mono);

  /// True for a phone in portrait and in landscape: a touch screen whose shortest side is less than 600 px.
  bool get isPhone => _mono.density == MonoDensity.touch && size.shortestSide < 600;

  /// True: a dialog, a menu, and a popover open as a bottom sheet.
  bool get opensSheets => isPhone || layout == MonoLayout.phone;

  /// The margin at the two sides of a page: 16 px, 24 px from 768 px, and 40 px from 1024 px.
  double get pageMargin => switch (layout) {
    MonoLayout.phone => _mono.space.x4,
    MonoLayout.tablet => _mono.space.x6,
    MonoLayout.desktop => _mono.space.x10,
  };
}

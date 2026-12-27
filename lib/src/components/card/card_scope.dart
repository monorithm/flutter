import 'package:flutter/widgets.dart';

import '../../base/skeleton.dart';

/// What a card tells to its parts.
class CardScope extends InheritedWidget {
  /// Gives the state of a card to [child].
  const CardScope({super.key, required this.interactive, required this.loading, required super.child});

  /// True for a link or a button. The card then has the title as its name.
  final bool interactive;

  /// True while the content loads.
  final bool loading;

  static const CardScope _none = CardScope(interactive: false, loading: false, child: SizedBox.shrink());

  /// The card around [context].
  static CardScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<CardScope>() ?? _none;

  @override
  bool updateShouldNotify(CardScope oldWidget) => interactive != oldWidget.interactive || loading != oldWidget.loading;
}

/// A part of a card. While the card loads, a shape covers the part. The part keeps its layout, thus the card keeps its size.
class LoadingShape extends StatelessWidget {
  /// Covers [child] while the card loads.
  const LoadingShape({super.key, this.radius, required this.child});

  /// The radius of the shape. The default is the one of the skeleton.
  final double? radius;

  /// The part.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isLoading = CardScope.of(context).loading;
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        Visibility(visible: !isLoading, maintainState: true, maintainAnimation: true, maintainSize: true, child: child),
        if (isLoading) Positioned.fill(child: SkeletonShape(radius: radius)),
      ],
    );
  }
}

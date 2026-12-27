import 'package:flutter/widgets.dart';

/// The layer of the tooltips: above each page, each dialog, and each toast. `MonoApp` has one.
///
/// Only one tip shows at a time.
class TipLayer extends StatefulWidget {
  /// Adds the layer above [child].
  const TipLayer({super.key, required this.child});

  /// The app.
  final Widget child;

  /// The layer of [context], or null.
  static TipLayerState? maybeOf(BuildContext context) => context.findAncestorStateOfType<TipLayerState>();

  @override
  State<TipLayer> createState() => TipLayerState();
}

/// The state of a [TipLayer].
class TipLayerState extends State<TipLayer> {
  Object? _owner;
  Widget? _tip;

  /// Shows [tip], a `Positioned` widget, for [owner]. The tip of a different owner goes away.
  void show(Object owner, Widget tip) => setState(() {
    _owner = owner;
    _tip = tip;
  });

  /// Removes the tip of [owner].
  void hide(Object owner) {
    if (_owner != owner || !mounted) return;
    setState(() {
      _owner = null;
      _tip = null;
    });
  }

  /// True while a tip of [owner] shows.
  bool shows(Object owner) => _owner == owner;

  @override
  Widget build(BuildContext context) =>
      Stack(fit: StackFit.expand, textDirection: TextDirection.ltr, children: [widget.child, ?_tip]);
}

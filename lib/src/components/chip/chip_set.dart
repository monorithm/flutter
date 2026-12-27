import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Tells the chips that they are in a set, and how many times the user cleared the set.
class ChipSet extends InheritedWidget {
  /// Gives [clears] to the chips in [child].
  const ChipSet({super.key, required this.clears, required super.child});

  /// The number of presses on the action that clears the set.
  final int clears;

  /// The nearest set, or null.
  static ChipSet? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ChipSet>();

  /// The place of the nearest set, to compare the sets of two chips.
  static Element? placeOf(BuildContext context) => context.getElementForInheritedWidgetOfExactType<ChipSet>();

  @override
  bool updateShouldNotify(ChipSet oldWidget) => clears != oldWidget.clears;
}

/// The lines of the chips in a set.
///
/// An input chip has the space for its target in its box, thus the gap between the lines is then smaller. An input chip can be
/// in a different widget, for example in a tooltip. Thus it tells the lines that it is there: see [RenderChipLines.of].
class ChipLines extends Wrap {
  /// Puts [children] in lines.
  const ChipLines({super.key, required this.gap, required this.inputGap, required super.children})
    : super(spacing: gap, runSpacing: gap, crossAxisAlignment: WrapCrossAlignment.center);

  /// The gap between two chips and between two lines.
  final double gap;

  /// The gap between two lines when an input chip is there.
  final double inputGap;

  @override
  RenderChipLines createRenderObject(BuildContext context) => RenderChipLines(
    gap: gap,
    inputGap: inputGap,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, covariant RenderChipLines renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject
      ..gap = gap
      ..inputGap = inputGap
      ..countInputs(0);
  }
}

/// The layout of [ChipLines].
class RenderChipLines extends RenderWrap {
  /// Makes the layout.
  RenderChipLines({required this.gap, required this.inputGap, super.crossAxisAlignment, super.textDirection})
    : super(spacing: gap, runSpacing: gap);

  /// The gap with no input chip.
  double gap;

  /// The gap with an input chip.
  double inputGap;

  int _inputs = 0;

  /// The lines around the chip of [context], or null.
  static RenderChipLines? of(BuildContext context) => context.findAncestorRenderObjectOfType<RenderChipLines>();

  /// Adds [change] to the number of the input chips. Call it in the build phase, before the layout of the same frame.
  void countInputs(int change) {
    _inputs += change;
    runSpacing = _inputs > 0 ? inputGap : gap;
  }
}

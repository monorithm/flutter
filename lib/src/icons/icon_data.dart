import 'dart:ui' show Path;

/// The drawing of one icon of the design: a line on a grid of 24 by 24, with round ends and round joins.
///
/// The class `MonoIcons` has one constant for each icon. An app that uses one icon gets only the drawing of that icon.
final class MonoIconData {
  /// The drawing with the name [name] and the commands [ops].
  const MonoIconData(this.name, this.ops, {this.mirror = false, this.fill, this.cut, this.rtlOps});

  /// The code of a command that starts a new line at a point: x, y.
  static const double move = 0;

  /// The code of a command that draws a straight line to a point: x, y.
  static const double line = 1;

  /// The code of a command that draws a cubic curve: the two control points, then the end point.
  static const double cubic = 2;

  /// The code of a command that closes the line. It has no numbers.
  static const double close = 3;

  /// The name of the icon in the design, for example `chevron-right`.
  final String name;

  /// The commands of the line in one list: a code ([move], [line], [cubic], or [close]), then its numbers.
  final List<double> ops;

  /// True if the drawing points to the start or to the end. Then a text direction from right to left needs its mirror.
  final bool mirror;

  /// True if the shape of the line is also filled, with the color of the line.
  final bool? fill;

  /// The commands of a line on top of a filled shape, in the color of the surface below the icon. Its width on the grid
  /// is 2.
  final List<double>? cut;

  /// The commands of a different drawing for a text direction from right to left. It replaces [ops].
  final List<double>? rtlOps;

  static final Expando<Path> _paths = Expando<Path>('MonoIconData');

  /// The path of [ops], on the grid. Each call gives the same object, thus do not change it.
  Path toPath() => _path(ops);

  /// The path of [rtlOps], on the grid. If the icon has no drawing of its own for a text direction from right to left,
  /// this is the result of [toPath]. It does not have the mirror of [mirror].
  Path toRtlPath() => _path(rtlOps ?? ops);

  /// The path of [cut], on the grid, or null if the icon has no such line.
  Path? toCutPath() => switch (cut) {
    final ops? => _path(ops),
    null => null,
  };

  static Path _path(List<double> ops) => _paths[ops] ??= _draw(ops);

  static Path _draw(List<double> ops) {
    final path = Path();
    var i = 0;
    while (i < ops.length) {
      final code = ops[i];
      if (code == move) {
        path.moveTo(ops[i + 1], ops[i + 2]);
        i += 3;
      } else if (code == line) {
        path.lineTo(ops[i + 1], ops[i + 2]);
        i += 3;
      } else if (code == cubic) {
        path.cubicTo(ops[i + 1], ops[i + 2], ops[i + 3], ops[i + 4], ops[i + 5], ops[i + 6]);
        i += 7;
      } else if (code == close) {
        path.close();
        i += 1;
      } else {
        throw ArgumentError.value(code, 'ops', 'This is not a command');
      }
    }
    return path;
  }

  @override
  String toString() => 'MonoIconData($name)';
}

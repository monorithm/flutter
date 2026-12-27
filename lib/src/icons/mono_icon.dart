import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'icon_data.dart';
import 'icons.g.dart';

/// An icon of the design, in the color of the text around it.
///
/// A screen reader does not read an icon. The control with the icon has the name.
class MonoIcon extends StatelessWidget {
  /// Shows [icon], for example `MonoIcons.search`.
  const MonoIcon(this.icon, {super.key, this.size, this.color});

  /// The icon.
  final MonoIconData icon;

  /// The size. The default is the size that the control gives, or the icon size of the density.
  final double? size;

  /// The color. The default is the color of the text at this place.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final size = this.size ?? IconSize.maybeOf(context) ?? context.mono.size.icon;
    final color = this.color ?? DefaultTextStyle.of(context).style.color ?? context.mono.color.fg;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _IconPainter(icon, color, Directionality.maybeOf(context) ?? TextDirection.ltr),
      ),
    );
  }
}

/// Gives the size of the icons to the widgets below it. A control uses it for the icons that an app gives.
///
/// An [Icon] of Flutter also gets the size, and the color of the text at this place.
class IconSize extends StatelessWidget {
  /// Gives [size] to [child].
  const IconSize({super.key, required this.size, required this.child});

  /// The size of an icon with no size of its own.
  final double size;

  /// The widgets that get the size.
  final Widget child;

  /// The size at [context], or null.
  static double? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_IconSizeScope>()?.size;

  @override
  Widget build(BuildContext context) => _IconSizeScope(
    size: size,
    child: IconTheme(
      data: IconThemeData(size: size, color: DefaultTextStyle.of(context).style.color ?? context.mono.color.fg),
      child: child,
    ),
  );
}

class _IconSizeScope extends InheritedWidget {
  const _IconSizeScope({required this.size, required super.child});

  final double size;

  @override
  bool updateShouldNotify(_IconSizeScope oldWidget) => size != oldWidget.size;
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.icon, this.color, this.direction);

  final MonoIconData icon;
  final Color color;
  final TextDirection direction;

  static const double _grid = MonoIconGrid.size;
  static const double _cutStroke = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final isRtl = direction == TextDirection.rtl;
    canvas
      ..save()
      ..scale(size.width / _grid, size.height / _grid);
    if (isRtl && icon.mirror && icon.rtlOps == null) {
      canvas
        ..translate(_grid, 0)
        ..scale(-1, 1);
    }
    final path = isRtl ? icon.toRtlPath() : icon.toPath();
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = MonoIconGrid.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final cut = icon.toCutPath();
    // The line of a cut is a hole: the surface below the icon shows in it.
    if (cut != null) canvas.saveLayer(const Rect.fromLTWH(0, 0, _grid, _grid), Paint());
    if (icon.fill ?? false) canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(path, line);
    if (cut != null) {
      canvas
        ..drawPath(
          cut,
          line
            ..strokeWidth = _cutStroke
            ..blendMode = BlendMode.dstOut,
        )
        ..restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_IconPainter oldDelegate) =>
      oldDelegate.icon != icon || oldDelegate.color != color || oldDelegate.direction != direction;
}

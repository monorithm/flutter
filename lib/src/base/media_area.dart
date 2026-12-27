import 'package:flutter/widgets.dart';

/// Tells the controls of an area that a picture is behind them. A control with no fill then has the colors on media.
class MediaArea extends InheritedWidget {
  /// Marks the area of [child].
  const MediaArea({super.key, required super.child}) : _isMedia = true;

  /// Marks a surface with its own fill above the picture, for example a menu that opens from a control of the area.
  const MediaArea.none({super.key, required super.child}) : _isMedia = false;

  final bool _isMedia;

  /// True when a picture is behind [context].
  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<MediaArea>()?._isMedia ?? false;

  @override
  bool updateShouldNotify(MediaArea oldWidget) => oldWidget._isMedia != _isMedia;
}

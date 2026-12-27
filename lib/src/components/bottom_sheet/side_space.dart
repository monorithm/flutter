import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/tokens.g.dart';

/// The space that the open side sheets of a window need at its end edge.
///
/// A page, an app shell, and the toasts read it, and they leave this space free. Thus a side sheet covers no part of the page.
final class SideSpace {
  SideSpace._();

  static final Expando<SideSpace> _spaces = Expando();

  /// The space in the window of [context].
  factory SideSpace.of(BuildContext context) => _spaces[View.of(context)] ??= SideSpace._();

  final ValueNotifier<double> _width = ValueNotifier(0);
  final List<Object> _holders = [];

  /// The width, 0 with no side sheet.
  ValueListenable<double> get width => _width;

  /// Keeps [width] free for [holder].
  void hold(Object holder, double width) {
    if (!_holders.contains(holder)) _holders.add(holder);
    _set(width);
  }

  /// Gives the space of [holder] back.
  void release(Object holder) {
    if (_holders.remove(holder) && _holders.isEmpty) _set(0);
  }

  void _set(double width) {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _width.value = _holders.isEmpty ? 0 : width);
    } else {
      _width.value = width;
    }
  }
}

/// True when the sheet of a place is a side sheet: on a computer, and on a tablet in landscape. A phone and a window with
/// less than 768 px have a bottom sheet.
bool hasSideSheet(BuildContext context) {
  final window = MonoWindow.of(context);
  return !window.opensSheets && (context.mono.density == MonoDensity.pointer || window.size.width > window.size.height);
}

/// Leaves the space of an open side sheet free at the end side of [child].
///
/// An app shell does it for its page. Use this widget for a page with no app shell.
class MonoSideSheetSpace extends StatelessWidget {
  /// Makes [child] smaller while a side sheet is open.
  const MonoSideSheetSpace({super.key, required this.child});

  /// The page.
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: SideSpace.of(context).width,
    builder: (context, width, child) => Padding(
      padding: EdgeInsetsDirectional.only(end: width),
      child: child,
    ),
    child: child,
  );
}

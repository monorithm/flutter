import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/bottom_edge.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/tokens.g.dart';
import 'side_keys.dart';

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

/// Leaves the space of an open side sheet free at the end side of [child]. Escape in a text field of [child] closes the sheet.
///
/// Each [MonoPageRoute] and each [MonoAppShell] does it. Use this widget only for the page of a different route, also for a page
/// in an app shell. The page then leaves the space one time. A page of a second navigator in a sheet leaves no space.
class MonoSideSheetSpace extends StatelessWidget {
  /// Makes [child] smaller while a side sheet is open.
  const MonoSideSheetSpace({super.key, required this.child});

  /// The page.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // A route keeps Escape for itself. Thus a page in the space of an app shell has its own actions. A page in a sheet, for example
    // a step of a task, is above the space.
    final hasSpace =
        context.findAncestorWidgetOfExactType<MonoSideSheetSpace>() != null || BottomEdge.isBuiltInSurface(context);
    return ValueListenableBuilder<double>(
      valueListenable: SideSpace.of(context).width,
      builder: (context, width, child) {
        final page = SideActions(isOn: width > 0, child: child!);
        return hasSpace ? page : EndSpace(width: width, child: page);
      },
      child: child,
    );
  }
}

/// Leaves [width] free at the end side of [child]. The child is then not at the edge of the window, and it has no safe area
/// there.
class EndSpace extends StatelessWidget {
  /// Makes [child] smaller by [width].
  const EndSpace({super.key, required this.width, required this.child});

  /// The free width, for example of a side sheet.
  final double width;

  /// The page.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isLtr = Directionality.of(context) == TextDirection.ltr;
    return _FreeSpace(
      width,
      child: MediaQuery(
        data: width > 0 ? media.removeViewPadding(removeLeft: !isLtr, removeRight: isLtr) : media,
        child: child,
      ),
    );
  }
}

/// The free space at the end side of a page. It is in each page, thus it has a type of its own.
class _FreeSpace extends Padding {
  _FreeSpace(double width, {super.child}) : super(padding: EdgeInsetsDirectional.only(end: width));
}

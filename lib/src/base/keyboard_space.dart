import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'bottom_edge.dart';
import 'motion.dart';

/// Counts a bar directly above the on-screen keyboard as a part of the keyboard.
///
/// Such a bar is the one with Next of a number keyboard, or the toolbar of a text editor: see [BarAboveKeyboard]. While it
/// shows, `MediaQuery.viewInsets` in [child] has its height too. Thus each page scrolls to its end above the bar, and the
/// actions at the bottom edge, a sheet, a dialog, and a toast are above it. None of them must know the bar.
///
/// The space comes in the same frame as the bar. It goes away in a short motion, because the end of a page goes down with it.
class KeyboardSpace extends StatefulWidget {
  /// Gives the space to all the pages and layers in [child].
  const KeyboardSpace({super.key, required this.child});

  /// The app.
  final Widget child;

  @override
  State<KeyboardSpace> createState() => _KeyboardSpaceState();
}

class _KeyboardSpaceState extends State<KeyboardSpace> with SingleTickerProviderStateMixin {
  late final AnimationController _space = AnimationController.unbounded(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );

  /// The heights of the bars. There can be two for a moment, while the focus goes from one field to the next.
  final Map<Object, double> _bars = {};
  double _keyboard = 0;

  /// The space at the end of the motion.
  double _aim = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final before = _keyboard;
    _keyboard = MediaQuery.viewInsetsOf(context).bottom;
    _follow();
    // The next keyboard is higher: it takes the place of the bar that goes away. Else the page goes up and then down.
    if (_keyboard > before && _space.value > _aim) _leaveFrom(math.max(_aim, _space.value - _keyboard + before));
  }

  @override
  void dispose() {
    _space.dispose();
    super.dispose();
  }

  /// [bar] has this height now. With 0, it is gone.
  void _tell(Object bar, double height) {
    if ((_bars[bar] ?? 0) == height) return;
    height > 0 ? _bars[bar] = height : _bars.remove(bar);
    // During a build, the pages have their space for this frame already.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _follow());
    } else {
      _follow();
    }
  }

  void _follow() {
    if (!mounted) return;
    final aim = _keyboard > 0 ? _bars.values.lastOrNull ?? 0.0 : 0.0;
    if (aim == _aim) return;
    _aim = aim;
    if (aim > _space.value || reducedMotionOf(context)) {
      _space.value = aim;
    } else {
      _leaveFrom(_space.value);
    }
  }

  void _leaveFrom(double space) {
    _space.value = space;
    final time = travelTime(context.mono, space - _aim);
    unawaited(_space.animateTo(_aim, duration: time, curve: context.mono.easing.easeInOut));
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return AnimatedBuilder(
      animation: _space,
      builder: (context, child) {
        final space = _space.value;
        return _KeyboardScope(
          state: this,
          keyboard: media.viewInsets.bottom,
          space: space,
          child: BottomEdge(
            leaving: math.max(0, space - _aim),
            child: MediaQuery(
              data: media.copyWith(
                viewInsets: media.viewInsets + EdgeInsets.only(bottom: space),
                padding: media.padding.copyWith(bottom: math.max(0, media.padding.bottom - space)),
              ),
              child: child!,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

class _KeyboardScope extends InheritedWidget {
  const _KeyboardScope({required this.state, required this.keyboard, required this.space, required super.child});

  final _KeyboardSpaceState state;

  /// The height of the keyboard with no bar.
  final double keyboard;

  /// The space of the bar in this frame.
  final double space;

  @override
  bool updateShouldNotify(_KeyboardScope oldWidget) =>
      state != oldWidget.state || keyboard != oldWidget.keyboard || space != oldWidget.space;
}

/// For a widget with a bar in the root overlay, directly above the on-screen keyboard.
///
/// The app counts the bar as a part of the keyboard, see [KeyboardSpace]. With no such widget around the overlay, for example in
/// an app with no `MonoRoot`, only the widget itself knows its bar: then the bar is above the actions at the bottom edge.
mixin BarAboveKeyboard<T extends StatefulWidget> on State<T> {
  /// The app that knows the bar.
  _KeyboardSpaceState? _told;

  /// The height of the bar, also while the keyboard is closed. 0: the widget has no bar now.
  @protected
  double get barHeight;

  /// True while the bar shows, because the keyboard is open.
  @protected
  bool get showsBar =>
      barHeight > 0 && (_aboveOverlay<_KeyboardScope>()?.keyboard ?? MediaQuery.viewInsetsOf(context).bottom) > 0;

  /// The distance from the bottom edge of the root overlay to the bar.
  @protected
  double get barPlace {
    // A part of the app between the page and the overlay can keep the page out of the keyboard. The overlay is there too.
    final scope = _aboveOverlay<_KeyboardScope>();
    if (scope == null) return BottomEdge.of(context);
    // An app can put the insets of the window around its pages, for example to limit the text size. They do not have the bar.
    final insets = _aboveOverlay<MediaQuery>()!.data.viewInsets.bottom;
    return insets == scope.keyboard ? insets : math.max(0, insets - scope.space);
  }

  /// The height of the bar for a [BottomEdge] around the field. 0 when the app knows the bar.
  @protected
  double get ownBarSpace {
    if (!showsBar) return 0;
    final scope = _aboveOverlay<_KeyboardScope>();
    final insets = _aboveOverlay<MediaQuery>()?.data.viewInsets.bottom;
    return scope == null || (scope.space > 0 && insets == scope.keyboard) ? barHeight : 0;
  }

  /// Tells the app that the bar comes or goes. Call it when the focus changes. The space is then there in the same frame as the
  /// bar.
  @protected
  void tellBar() {
    final height = barHeight;
    if (height == 0 && _told == null) return;
    final app = height > 0 ? _aboveOverlay<_KeyboardScope>()?.state : null;
    if (app != _told) _told?._tell(this, 0);
    (_told = app)?._tell(this, height);
  }

  /// The widget [W] around the root overlay. This widget builds again when it changes.
  W? _aboveOverlay<W extends InheritedWidget>() {
    final overlay = Overlay.maybeOf(context, rootOverlay: true)?.context;
    final found = overlay?.getElementForInheritedWidgetOfExactType<W>();
    return found == null ? null : context.dependOnInheritedElement(found) as W;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    tellBar();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    tellBar();
  }

  @override
  void dispose() {
    _told?._tell(this, 0);
    super.dispose();
  }
}

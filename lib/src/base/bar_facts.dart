import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// What the app bar of a shell shows. The page below the bar does not show it a second time.
///
/// An app can put its bar into a widget of its own. Thus the shell does not look at the widget that the app gives: the bar tells
/// it when it comes into the tree.
class BarFacts extends ChangeNotifier {
  Object? _bar;
  bool _hasMainHeading = false;
  String? _pathEnd;
  bool _isDisposed = false;

  /// True when the bar has the main heading of the screen.
  bool get hasMainHeading => _hasMainHeading;

  /// The last level of the breadcrumb of the bar: the page that the bar names. Null for a bar with no breadcrumb.
  String? get pathEnd => _pathEnd;

  void _set(Object? bar, {required bool hasMainHeading, required String? pathEnd}) {
    _bar = bar;
    if (hasMainHeading == _hasMainHeading && pathEnd == _pathEnd) return;
    _hasMainHeading = hasMainHeading;
    _pathEnd = pathEnd;
    // The page is built after the bar, in the layout of the same frame. A page that was built before it changes in the next one.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_isDisposed) notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  /// A bar that goes to a different place in the tree, or that a different bar replaces, is not a change.
  void _remove(Object bar) {
    if (_bar != bar) return;
    _bar = null;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_isDisposed && _bar == null) _set(null, hasMainHeading: false, pathEnd: null);
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

/// The place of the bar of a shell. A bar in the content of a page is not in it.
class BarPlace extends InheritedWidget {
  /// Makes the place for the bar in [child].
  const BarPlace({super.key, required this.facts, required super.child});

  /// What the bar shows.
  final BarFacts facts;

  @override
  bool updateShouldNotify(BarPlace oldWidget) => facts != oldWidget.facts;
}

/// Tells the shell around an app bar what the bar shows.
class BarTeller extends StatefulWidget {
  /// Makes a part that tells it for [child].
  const BarTeller({super.key, required this.hasMainHeading, required this.pathEnd, required this.child});

  /// True when the bar has the main heading of the screen.
  final bool hasMainHeading;

  /// The last level of the breadcrumb of the bar, or null.
  final String? pathEnd;

  /// The bar.
  final Widget child;

  @override
  State<BarTeller> createState() => _BarTellerState();
}

class _BarTellerState extends State<BarTeller> {
  BarFacts? _facts;

  void _tell() => _facts?._set(this, hasMainHeading: widget.hasMainHeading, pathEnd: widget.pathEnd);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _facts = context.dependOnInheritedWidgetOfExactType<BarPlace>()?.facts;
    _tell();
  }

  @override
  void didUpdateWidget(BarTeller oldWidget) {
    super.didUpdateWidget(oldWidget);
    _tell();
  }

  @override
  void deactivate() {
    _facts?._remove(this);
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

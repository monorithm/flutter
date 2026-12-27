import 'package:flutter/widgets.dart';

/// For a part that tells its own state with a message or a moment, for example an alert that comes or a load that starts.
///
/// A closed tab and a closed section of an accordion can have their content in the tree. A part in them tells nothing before the
/// user opens them, and then it tells only its newest state.
mixin TellsWhenShown<T extends StatefulWidget> on State<T> {
  VoidCallback? _waiting;

  /// Calls [tell] now, or when a parent shows this part. A new call replaces the one that waits. Do not call it in `initState`.
  @protected
  void whenShown(VoidCallback tell) {
    _waiting = null;
    Visibility.of(context) ? tell() : _waiting = tell;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_waiting case final tell? when Visibility.of(context)) {
      _waiting = null;
      tell();
    }
  }
}

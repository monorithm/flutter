import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// The tone of a toast. Each tone has its icon and its moment.
enum MonoToastTone {
  /// New content that comes while the user is in the app, for example a new order.
  info,

  /// The result of an action that the user started.
  success,

  /// A result with a condition that the user must see. No error occurred.
  warning,

  /// An action that did not complete. The toast stays until the user closes it.
  danger,

  /// A task that continues. Change the toast to the result with `MonoToast.update`.
  loading,
}

/// The one action of a toast.
@immutable
final class MonoToastAction {
  /// Makes the action. A null [onPressed] disables it.
  const MonoToastAction({required this.label, required this.onPressed, this.disabledReason});

  /// A verb, for example Undo or Retry.
  final String label;

  /// Starts the action. Then the toast closes.
  final VoidCallback? onPressed;

  /// The cause of the disabled state, for a screen reader. Also tell it in the text of the toast.
  final String? disabledReason;

  /// True when the two do the same. A function that a callback makes is a different one at each call.
  bool _isSame(MonoToastAction other) =>
      label == other.label && onPressed == other.onPressed && disabledReason == other.disabledReason;
}

/// What a toast shows.
@immutable
final class ToastContent {
  /// Makes the content.
  const ToastContent({required this.tone, required this.title, this.text, this.action, this.onDismiss});

  /// The tone.
  final MonoToastTone tone;

  /// The result, or the activity of a loading toast.
  final String title;

  /// The detail.
  final String? text;

  /// The action.
  final MonoToastAction? action;

  /// The user closed the toast.
  final VoidCallback? onDismiss;

  /// True: the toast has no timer, and it has a close button.
  bool get stays => tone == MonoToastTone.loading || tone == MonoToastTone.danger || action != null;

  /// True when the two show the same and their actions do the same. An Undo of a different product is a different toast.
  bool isSame(ToastContent other) {
    final action = this.action, next = other.action;
    return tone == other.tone &&
        title == other.title &&
        text == other.text &&
        (action == null || next == null ? action == next : action._isSame(next));
  }
}

/// The state of a toast in its queue.
enum ToastPhase {
  /// It waits in the queue.
  waits,

  /// It is on the screen.
  shows,

  /// It goes out.
  leaves,

  /// It is gone.
  gone,
}

/// One toast of a [ToastQueue].
final class ToastEntry {
  ToastEntry._(this._content, this.cause);

  ToastContent _content;
  ToastPhase _phase = ToastPhase.waits;

  /// What it shows.
  ToastContent get content => _content;

  /// Where it is.
  ToastPhase get phase => _phase;

  /// The place that gets the focus when the toast closes with the focus. The queue does not read it.
  final Object? cause;

  /// True after the first build of the toast. Before it, no person saw the toast.
  bool isBuilt = false;
}

/// The toasts of an app, and the ones that wait: a maximum of three show at the same time, in the sequence in which they
/// come.
final class ToastQueue extends ChangeNotifier {
  /// The maximum number of toasts on the screen.
  static const int limit = 3;

  final List<ToastEntry> _shown = [];
  final List<ToastEntry> _items = [];
  final List<ToastEntry> _waiting = [];

  /// The toasts on the screen and those that go out, the oldest first.
  List<ToastEntry> get items => _items;

  /// The toasts on the screen, the oldest first.
  List<ToastEntry> get shown => _shown;

  /// Called before a toast goes out. With `byUser`, the user closes it: with a button of the toast, or with Escape.
  void Function(ToastEntry entry, {required bool byUser})? onLeave;

  /// Called before a toast on the screen gets a different content.
  void Function(ToastEntry entry, ToastContent next)? onChange;

  /// Shows a toast, or puts it in the queue. A toast that is the same as one on the screen or in the queue does not come
  /// again. Two loading toasts can be the same, because each one has its task.
  ToastEntry add(ToastContent content, {Object? cause}) {
    if (content.tone != MonoToastTone.loading) {
      for (final entry in [..._shown, ..._waiting]) {
        if (entry._content.isSame(content)) return entry;
      }
    }
    final entry = ToastEntry._(content, cause);
    _waiting.add(entry);
    if (_shown.length >= limit) {
      final oldest = _shown.where((entry) => !entry._content.stays).firstOrNull;
      if (oldest != null) _leave(oldest);
    }
    _pump();
    _changed();
    return entry;
  }

  /// Changes a toast in its position. A toast that the user closed does not come back.
  void update(ToastEntry entry, ToastContent content) {
    if (entry._phase == ToastPhase.leaves || entry._phase == ToastPhase.gone) return;
    if (entry._phase == ToastPhase.shows) onChange?.call(entry, content);
    entry._content = content;
    _changed();
  }

  /// Closes a toast, or removes it from the queue. [byUser] is true for the action of the toast.
  void close(ToastEntry entry, {bool byUser = false}) {
    if (_waiting.remove(entry)) {
      entry._phase = ToastPhase.gone;
    } else if (entry._phase == ToastPhase.shows) {
      _leave(entry, byUser: byUser);
      _pump();
    } else {
      return;
    }
    _changed();
  }

  /// The user closes a toast with its close button or with Escape.
  void dismiss(ToastEntry entry) {
    if (entry._phase != ToastPhase.shows) return;
    close(entry, byUser: true);
    entry._content.onDismiss?.call();
  }

  /// Closes all the toasts and empties the queue.
  void closeAll() {
    for (final entry in _waiting) {
      entry._phase = ToastPhase.gone;
    }
    _waiting.clear();
    for (final entry in [..._shown]) {
      _leave(entry);
    }
    _changed();
  }

  /// The exit of a toast is at its end.
  void remove(ToastEntry entry) {
    if (!_items.remove(entry)) return;
    entry._phase = ToastPhase.gone;
    _changed();
  }

  void _leave(ToastEntry entry, {bool byUser = false}) {
    onLeave?.call(entry, byUser: byUser);
    _shown.remove(entry);
    if (entry.isBuilt) {
      entry._phase = ToastPhase.leaves;
    } else {
      // It came in the same frame. Thus it goes with no motion, no moment, and no message.
      entry._phase = ToastPhase.gone;
      _items.remove(entry);
    }
  }

  void _pump() {
    while (_shown.length < limit && _waiting.isNotEmpty) {
      final entry = _waiting.removeAt(0);
      entry._phase = ToastPhase.shows;
      _shown.add(entry);
      _items.add(entry);
    }
  }

  // An app can also show a toast while it builds.
  void _changed() => outsideBuild(notifyListeners);
}

/// Does [work] now, or after the frame when the app builds.
void outsideBuild(VoidCallback work) {
  final scheduler = SchedulerBinding.instance;
  if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
    scheduler.addPostFrameCallback((_) => work());
  } else {
    work();
  }
}

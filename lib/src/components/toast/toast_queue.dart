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
  const MonoToastAction({required this.label, required this.onPressed, this.disabledReason})
    : assert(label != '', 'The label is not empty: it is the verb on the button, and its name for a screen reader');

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
  const ToastContent({required this.tone, required this.title, this.text, this.action});

  /// The tone.
  final MonoToastTone tone;

  /// The result, or the activity of a loading toast.
  final String title;

  /// The detail.
  final String? text;

  /// The action.
  final MonoToastAction? action;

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
  ToastEntry._(this._content);

  ToastContent _content;
  ToastPhase _phase = ToastPhase.waits;
  Object? _cause;
  int _repeats = 0;

  /// The parts of the app that have the toast, the newest last.
  final List<ToastHandle> _handles = [];

  /// What it shows.
  ToastContent get content => _content;

  /// Where it is.
  ToastPhase get phase => _phase;

  /// The place that gets the focus when the toast closes with the focus, from the newest call that shows the toast. The queue
  /// does not read it.
  Object? get cause => _cause;

  /// How many times the app showed the same toast again.
  int get repeats => _repeats;

  /// True after the first build of the toast. Before it, no person saw the toast.
  bool isBuilt = false;
}

/// One call that shows a toast. Two calls for the same toast have the same [entry].
final class ToastHandle {
  ToastHandle._(this._cause, this._onDismiss);

  final Object? _cause;
  VoidCallback? _onDismiss;
  late ToastEntry _entry;

  /// The toast.
  ToastEntry get entry => _entry;

  /// False after [ToastQueue.release], and after the toast closed.
  bool get isOpen =>
      _entry._handles.contains(this) && (_entry._phase == ToastPhase.waits || _entry._phase == ToastPhase.shows);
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

  /// Called before a toast on the screen gets its next content, and when the app shows the same toast again. The time of the
  /// toast then starts again.
  void Function(ToastEntry entry, ToastContent next)? onChange;

  /// Shows a toast, or puts it in the queue. [onDismiss] tells that the user closed it.
  ///
  /// A toast that is the same as one on the screen or in the queue does not come again: the two handles have one toast. Two
  /// loading toasts can be the same, because each one has its task.
  ToastHandle add(ToastContent content, {VoidCallback? onDismiss, Object? cause}) {
    final handle = ToastHandle._(cause, onDismiss);
    _put(handle, content);
    return handle;
  }

  void _put(ToastHandle handle, ToastContent content) {
    var entry = content.tone == MonoToastTone.loading
        ? null
        : [..._shown, ..._waiting].where((entry) => entry._content.isSame(content)).firstOrNull;
    if (entry != null) {
      entry._repeats++;
      if (entry._phase == ToastPhase.shows) onChange?.call(entry, content);
    } else {
      entry = ToastEntry._(content);
      _waiting.add(entry);
      if (_shown.length >= limit) {
        final oldest = _shown.where((entry) => !entry._content.stays).firstOrNull;
        if (oldest != null) _leave(oldest);
      }
      _pump();
    }
    entry._cause = handle._cause;
    entry._handles.add(handle);
    handle._entry = entry;
    _changed();
  }

  /// Changes the toast of [handle] in its position. When a different open handle has the same toast, that toast stays as it is,
  /// and [handle] gets a toast of its own. A toast that closed does not come back.
  void update(ToastHandle handle, ToastContent content, {VoidCallback? onDismiss}) {
    if (!handle.isOpen) return;
    handle._onDismiss = onDismiss;
    final entry = handle._entry;
    if (entry._handles.length > 1 && !entry._content.isSame(content)) {
      entry._handles.remove(handle);
      _put(handle, content);
      return;
    }
    if (entry._phase == ToastPhase.shows) onChange?.call(entry, content);
    entry._content = content;
    _changed();
  }

  /// Closes [handle]. The toast closes when no other open handle has it.
  void release(ToastHandle handle) {
    if (!handle.isOpen) return;
    final entry = handle._entry;
    entry._handles.remove(handle);
    if (entry._handles.isEmpty) close(entry);
  }

  /// Closes a toast for all its handles, or removes it from the queue. [byUser] is true for the action of the toast.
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
    // A set: a function that two handles have gets one message.
    final messages = {for (final handle in entry._handles) ?handle._onDismiss};
    close(entry, byUser: true);
    for (final tell in messages) {
      tell();
    }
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

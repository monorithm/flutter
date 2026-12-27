import 'package:flutter/widgets.dart';

import '../../app/toast_layer.dart';
import 'toast_host.dart';
import 'toast_queue.dart';

export 'toast_queue.dart' show MonoToastAction, MonoToastTone;

/// The toasts of the app. A toast confirms a result that the user cannot see on the screen.
///
/// The toasts are above each page and each dialog, at the bottom edge of the window. A maximum of three show at the same
/// time, and the others wait. A toast closes after 5 s. A toast with an action, a danger toast, and a loading toast stay
/// until the user closes them.
///
/// Get the toasts before an `await`. They stay correct when the page goes away.
///
/// ```dart
/// final toasts = MonoToasts.of(context);
/// await hideProduct(product);
/// toasts.show(
///   tone: MonoToastTone.success,
///   title: 'Product hidden',
///   action: MonoToastAction(label: 'Undo', onPressed: () => showProduct(product)),
/// );
/// ```
///
/// For a message about the page, use a banner. For a message about a section or a field, use an alert.
final class MonoToasts {
  MonoToasts._(this._layer) {
    outsideBuild(() {
      if (_layer.mounted) _layer.host = (context) => ToastHost(queue: _queue);
    });
  }

  /// The toasts of the app around [context]. The app must have a `MonoApp` or a `MonoRoot`.
  factory MonoToasts.of(BuildContext context) {
    final layer = ToastLayer.maybeOf(context);
    if (layer == null) throw FlutterError('MonoToasts.of: put a MonoApp or a MonoRoot around the app.');
    return _all[layer] ??= MonoToasts._(layer);
  }

  static final Expando<MonoToasts> _all = Expando();

  final ToastLayerState _layer;
  final ToastQueue _queue = ToastQueue();
  final Expando<MonoToast> _toasts = Expando();

  /// Shows a toast, or puts it in the queue when three toasts show.
  ///
  /// - [title] tells the result: "Product hidden", or "Changes not saved", and never only "Error". For
  ///   [MonoToastTone.loading], it tells the activity: "Uploading 3 photos".
  /// - [text] is a detail, for example the name of the product.
  /// - [onDismiss] tells that the user closed the toast with its close button or with Escape. The end of the timer, the
  ///   action, and [MonoToast.close] do not call it.
  ///
  /// A toast with the tone, the title, the text, and the action of a toast that shows or waits does not come again: you get that
  /// toast. Two actions are the same when they have the same label and the same function. Thus the Undo of a second product is a
  /// second toast.
  MonoToast show({
    required MonoToastTone tone,
    required String title,
    String? text,
    MonoToastAction? action,
    VoidCallback? onDismiss,
  }) {
    final entry = _queue.add(
      ToastContent(tone: tone, title: title, text: text, action: action, onDismiss: onDismiss),
      cause: ToastCause.now(_layer),
    );
    return _toasts[entry] ??= MonoToast._(_queue, entry);
  }

  /// Closes all the toasts, and removes those that wait.
  void closeAll() => _queue.closeAll();
}

/// One toast of [MonoToasts].
final class MonoToast {
  MonoToast._(this._queue, this._entry);

  final ToastQueue _queue;
  final ToastEntry _entry;

  /// True after the toast closed.
  bool get isClosed => _entry.phase == ToastPhase.leaves || _entry.phase == ToastPhase.gone;

  /// Changes the full content of the toast in its position, for example a loading toast to its result. A result that closes
  /// after a time then gets its 5 s. After the user closed the toast, it does nothing.
  void update({
    required MonoToastTone tone,
    required String title,
    String? text,
    MonoToastAction? action,
    VoidCallback? onDismiss,
  }) => _queue.update(_entry, ToastContent(tone: tone, title: title, text: text, action: action, onDismiss: onDismiss));

  /// Closes the toast, or removes it from the queue.
  void close() => _queue.close(_entry);
}

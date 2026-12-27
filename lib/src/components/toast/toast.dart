import 'package:flutter/widgets.dart';

import '../../app/toast_layer.dart';
import 'toast_host.dart';
import 'toast_queue.dart';

export 'toast_queue.dart' show MonoToastAction, MonoToastTone;
export 'toast_space.dart';

/// The toasts of the app. A toast confirms a result that the user cannot see on the screen.
///
/// The toasts are above each page and each dialog, at the bottom edge of the window. On a phone, they move out of a sheet, thus
/// they cover no action of it. A maximum of three show at the same time, and the others wait. A toast closes after 5 s, or
/// after 20 s with a screen reader. A toast with an action, a danger toast, and a loading toast stay until the user closes them.
///
/// Get the toasts before an `await`. They stay correct when the page goes away.
///
/// ```dart
/// final toasts = MonoToasts.of(context);
/// await hideProduct(product);
/// toasts.show(
///   title: 'Product hidden',
///   action: MonoToastAction(label: 'Undo', onPressed: () => showProduct(product)),
/// );
/// ```
///
/// With no tone, a toast shows a success. For a result that did not come, give [MonoToastTone.danger].
///
/// A toast can cover a control of the app at the bottom edge, for example a round button in the corner. Put a [MonoToastSpace]
/// around this control: then the toasts show above it.
///
/// For a message about the page, use a banner. For a message about a section or a field, use an alert.
final class MonoToasts {
  MonoToasts._(this._layer) {
    outsideBuild(() {
      if (!_layer.mounted) return;
      final parts = _layer.parts;
      _layer.host = (context) => ToastHost(queue: _queue, parts: parts);
    });
  }

  /// The toasts of the app around [context]. The app must have a `MonoApp` or a `MonoRoot`.
  factory MonoToasts.of(BuildContext context) {
    final layer = ToastLayer.maybeOf(context);
    if (layer == null) {
      throw FlutterError.fromParts([
        ErrorSummary('MonoToasts.of: no MonoApp or MonoRoot is around this widget.'),
        ErrorHint(
          'Use a MonoApp. In a MaterialApp, a CupertinoApp, or a WidgetsApp, put a MonoRoot into its builder:\n'
          '  builder: (context, child) => MonoRoot(child: child!)',
        ),
      ]);
    }
    return _all[layer] ??= MonoToasts._(layer);
  }

  static final Expando<MonoToasts> _all = Expando();

  final ToastLayerState _layer;
  final ToastQueue _queue = ToastQueue();

  /// Shows a toast, or puts it in the queue when three toasts show.
  ///
  /// - [title] tells the result: "Product hidden", or "Changes not saved", and never only "Error". For
  ///   [MonoToastTone.loading], it tells the activity: "Uploading 3 photos".
  /// - [text] is a detail, for example the name of the product.
  /// - [onDismiss] tells that the user closed the toast with its close button or with Escape. The end of the timer, the
  ///   action, and [MonoToast.close] do not call it.
  ///
  /// A toast with the tone, the title, the text, and the action of a toast that shows or waits does not come again: that toast
  /// stays in its place, and its 5 s start again. Two actions are the same when they have the same label and the same function.
  /// Thus the Undo of a second product is a second toast.
  ///
  /// Each call gives an object of its own, also for the same toast, and each [onDismiss] gets its message. Thus one part of the
  /// app does not close or change the message of a different part, for example "No connection".
  MonoToast show({
    MonoToastTone tone = MonoToastTone.success,
    required String title,
    String? text,
    MonoToastAction? action,
    VoidCallback? onDismiss,
  }) => MonoToast._(
    _queue,
    _queue.add(
      _contentOf(tone: tone, title: title, text: text, action: action),
      onDismiss: onDismiss,
      cause: ToastCause.now(_layer),
    ),
  );

  /// Closes all the toasts, and removes those that wait.
  void closeAll() => _queue.closeAll();
}

/// One toast of [MonoToasts], for the part of the app that showed it.
final class MonoToast {
  MonoToast._(this._queue, this._handle);

  final ToastQueue _queue;
  final ToastHandle _handle;

  /// True after [close], and after the toast closed: the user, the end of its time, or its action closes it for each part of
  /// the app.
  bool get isClosed => !_handle.isOpen;

  /// Changes the full content of the toast in its position, for example a loading toast to its result. A result that closes
  /// after a time then gets its 5 s. After the toast closed, it does nothing.
  ///
  /// A part that you do not give does not stay: the tone becomes [MonoToastTone.success], and the text and the action go away.
  /// Thus give [MonoToastTone.loading] again while the task continues.
  ///
  /// When a different part of the app shows the same toast, that toast stays as it is, and this one becomes a toast of its own.
  void update({
    MonoToastTone tone = MonoToastTone.success,
    required String title,
    String? text,
    MonoToastAction? action,
    VoidCallback? onDismiss,
  }) => _queue.update(
    _handle,
    _contentOf(tone: tone, title: title, text: text, action: action),
    onDismiss: onDismiss,
  );

  /// Closes the toast, or removes it from the queue. When more than one call of [MonoToasts.show] shows the same toast, it
  /// closes after the close of each of them.
  void close() => _queue.release(_handle);
}

ToastContent _contentOf({
  required MonoToastTone tone,
  required String title,
  required String? text,
  required MonoToastAction? action,
}) {
  assert(title.trim().isNotEmpty, 'A toast needs a title: it tells the result.');
  return ToastContent(tone: tone, title: title, text: text, action: action);
}

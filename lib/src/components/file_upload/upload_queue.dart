import 'dart:async';

import 'package:flutter/foundation.dart';

import 'upload_model.dart';

/// The number of uploads at the same time. The other files wait.
const int _atOneTime = 3;

/// The time that a video has to give its length. After it, the upload starts, and the server examines the video.
const Duration _patience = Duration(seconds: 4); // ignore-rule: a time of the input, not a motion

/// What the queue gets from the field.
abstract interface class UploadHost {
  /// The files now.
  List<MonoUploadItem> get items;

  /// Changes the files.
  set items(List<MonoUploadItem> items);

  /// Sends a file.
  MonoUploadFunction get upload;

  /// The limits of the files.
  MonoUploadLimits get limits;

  /// Reads the length of a video.
  Future<Duration?> Function(MonoUploadFile file)? get readVideoLength;

  /// A file is ready, it failed, or the queue refused it because of its length.
  void tell(MonoUploadItem item);
}

/// The uploads of a field: three at the same time, the others wait. The field has the files, thus a form or the app can
/// change them at each time.
class UploadQueue {
  /// Makes the queue of [host].
  UploadQueue(this.host);

  /// The field.
  final UploadHost host;

  final Map<Object, _Run> _runs = {};
  final List<Object> _waiting = [];
  final Set<Object> _examined = {};
  final Map<Object, ValueNotifier<double>> _amounts = {};
  bool _isStopped = false;

  /// The part of the file [item] that the server has. It is less than 1 until the upload ends.
  ValueListenable<double> amountOf(MonoUploadItem item) => _amounts[item.id] ??= ValueNotifier(item.progress);

  MonoUploadItem? _find(Object id) => host.items.where((item) => item.id == id).firstOrNull;

  void _set(MonoUploadItem next) => host.items = [for (final item in host.items) item.id == next.id ? next : item];

  /// Compares the uploads with the files. An upload with no file stops, and a file that is not complete starts. A file of the
  /// app with no data does not start.
  void follow() {
    final ids = {for (final item in host.items) item.id};
    for (final id in {..._runs.keys, ..._waiting, ..._examined}.difference(ids)) {
      _cancel(id);
    }
    _amounts.removeWhere((id, _) => !ids.contains(id));
    for (final item in host.items) {
      final id = item.id;
      if (!item.isPending || item.file.data == null) continue;
      if (_runs.containsKey(id) || _waiting.contains(id) || _examined.contains(id)) continue;
      if (item.state == MonoUploadState.processing) _set(item.withState(MonoUploadState.uploading));
      _amounts[id]?.value = 0;
      unawaited(start(item));
    }
  }

  /// Examines the length of a video, and then puts the file in the queue.
  Future<void> start(MonoUploadItem item) async {
    final id = item.id;
    final read = host.readVideoLength;
    if (item.file.kind == MonoUploadKind.video && item.file.length == null && read != null) {
      _examined.add(id);
      Duration? length;
      try {
        length = await read(item.file).timeout(_patience, onTimeout: () => null);
      } on Object catch (error, stack) {
        _report(error, stack);
      }
      // The user removed the file, or the field went away.
      if (!_examined.remove(id)) return;
      final now = _find(id);
      if (now == null) return;
      if (length != null) {
        final MonoUploadFile(:name, :type, :size, :preview, :data) = now.file;
        final file = MonoUploadFile(name: name, type: type, size: size, length: length, preview: preview, data: data);
        final problem = host.limits.problemOfLength(length);
        final next = now.withState(problem == null ? now.state : MonoUploadState.refused, file: file, problem: problem);
        _set(next);
        if (problem != null) return host.tell(next);
      }
    }
    _waiting.add(id);
    _next();
  }

  void _next() {
    while (!_isStopped && _runs.length < _atOneTime && _waiting.isNotEmpty) {
      final id = _waiting.removeAt(0);
      final item = _find(id);
      if (item != null) unawaited(_run(id, item.file));
    }
  }

  Future<void> _run(Object id, MonoUploadFile file) async {
    late final _Run run;
    run = _runs[id] = _Run((fraction) {
      if (_runs[id] == run) _progress(id, fraction);
    });
    MonoUploadResult? result;
    var failed = false;
    try {
      result = await host.upload(file, run);
    } on Object catch (error, stack) {
      failed = true;
      if (!run.isCanceled) _report(error, stack);
    }
    if (run.isCanceled) return;
    _runs.remove(id);
    final now = _find(id);
    if (now != null) {
      final MonoUploadFile(:name, :type, :size, :length, :preview, :data) = now.file;
      final next = failed
          ? now.withState(MonoUploadState.failed)
          : now.withState(
              MonoUploadState.ready,
              value: result?.value,
              file: MonoUploadFile(
                name: name,
                type: type,
                size: size,
                length: length,
                preview: result?.preview ?? preview,
                data: data,
              ),
            );
      _amounts.remove(id);
      _set(next);
      host.tell(next);
    }
    _next();
  }

  /// An exception is a failed upload. An error of the program is also a failed upload, but the developer must see it.
  void _report(Object error, StackTrace stack) {
    if (error is! Error) return;
    FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'monorithm_ui'));
  }

  void _progress(Object id, double fraction) {
    final item = _find(id);
    if (item == null || item.state != MonoUploadState.uploading) return;
    // At the full amount, the server did not confirm the file.
    if (fraction >= 1) return _set(item.withState(MonoUploadState.processing));
    // An app that divides by a length of 0 gives NaN.
    (_amounts[id] ??= ValueNotifier(0)).value = fraction > 0 ? fraction : 0;
  }

  /// Sends a failed file again. Its position does not change.
  void retry(Object id) {
    final item = _find(id);
    if (item?.state != MonoUploadState.failed) return;
    _amounts[id]?.value = 0;
    // The file is in the list before the change, thus [follow] does not start it a second time.
    _waiting.add(id);
    _set(item!.withState(MonoUploadState.uploading));
    _next();
  }

  void _cancel(Object id) {
    _runs.remove(id)?.cancel();
    _waiting.remove(id);
    _examined.remove(id);
    _next();
  }

  /// The field goes away: each upload stops.
  void stop() {
    _isStopped = true;
    for (final id in {..._runs.keys, ..._examined}) {
      _cancel(id);
    }
    _waiting.clear();
  }
}

class _Run implements MonoUploadControls {
  _Run(this._onProgress);

  final ValueChanged<double> _onProgress;
  final Completer<void> _end = Completer();

  void cancel() => _end.complete();

  @override
  bool get isCanceled => _end.isCompleted;

  @override
  Future<void> get canceled => _end.future;

  @override
  void progress(double fraction) => _onProgress(fraction);
}

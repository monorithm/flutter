import 'package:flutter/widgets.dart';

import '../../base/file_name.dart';

/// The kind of a file. [image] and [video] can have a picture, [file] is each other type, for example a PDF file.
enum MonoUploadKind {
  /// A photo or a different image.
  image,

  /// A video.
  video,

  /// A file of a different type.
  file,
}

/// The state of a file in a `MonoFileUpload`.
enum MonoUploadState {
  /// The app sends the file.
  uploading,

  /// The server has the file and prepares it.
  processing,

  /// The file is complete. A form sends its value.
  ready,

  /// The upload did not complete.
  failed,

  /// The component refused the file before its upload.
  refused,
}

/// A file from the picker, a drop, or a paste.
@immutable
final class MonoUploadFile {
  /// Describes a file.
  const MonoUploadFile({required this.name, this.type, this.size, this.length, this.preview, this.data});

  /// The name with its extension.
  final String name;

  /// The type, for example `image/jpeg`. Null or empty: the extension of the name gives it.
  final String? type;

  /// The size in bytes. The limits of the size need it: with no size, the component takes a file of each size.
  final int? size;

  /// The length of a video. See also `MonoFileUpload.readVideoLength`.
  final Duration? length;

  /// The picture: the image, or an image of the video. With no picture, the name shows.
  final ImageProvider? preview;

  /// The file itself, for example its path or its bytes. The component gives it back to `onUpload` and does not read it.
  ///
  /// A file with no data is only on the server. A failed upload with no data cannot start again.
  final Object? data;

  // Some systems give an empty text for a type that they do not know.
  String get _type => switch (type) {
    final type? when type.isNotEmpty => type.toLowerCase(),
    _ => _types[fileType(name)] ?? '',
  };

  /// The kind, from the type.
  MonoUploadKind get kind => _kindOf(_type);
}

/// The types by the extension, because some systems give a file with no type.
const Map<String, String> _types = {
  'JPG': 'image/jpeg',
  'JPEG': 'image/jpeg',
  'PNG': 'image/png',
  'WEBP': 'image/webp',
  'GIF': 'image/gif',
  'AVIF': 'image/avif',
  'HEIC': 'image/heic',
  'HEIF': 'image/heif',
  'MP4': 'video/mp4',
  'M4V': 'video/x-m4v',
  'MOV': 'video/quicktime',
  'WEBM': 'video/webm',
  'PDF': 'application/pdf',
};

MonoUploadKind _kindOf(String type) => type.startsWith('image/')
    ? MonoUploadKind.image
    : type.startsWith('video/')
    ? MonoUploadKind.video
    : MonoUploadKind.file;

/// The reason for a refused file, with the limit.
@immutable
final class MonoUploadProblem {
  /// The form cannot use the type.
  const MonoUploadProblem.wrongType() : bytes = null, length = null;

  /// The file has more than [bytes].
  const MonoUploadProblem.tooLarge(int this.bytes) : length = null;

  /// The video is longer than [length].
  const MonoUploadProblem.tooLong(Duration this.length) : bytes = null;

  /// The limit of the size in bytes.
  final int? bytes;

  /// The limit of the length.
  final Duration? length;

  @override
  bool operator ==(Object other) => other is MonoUploadProblem && other.bytes == bytes && other.length == length;

  @override
  int get hashCode => Object.hash(bytes, length);
}

/// A file in a `MonoFileUpload`, with its state.
@immutable
final class MonoUploadItem {
  /// Describes a file. A file that the server has is [MonoUploadState.ready].
  const MonoUploadItem({
    required this.id,
    required this.file,
    this.state = MonoUploadState.ready,
    this.progress = 0,
    this.problem,
    this.value,
  });

  /// A name that no other item of the field has.
  final Object id;

  /// The file.
  final MonoUploadFile file;

  /// The state.
  final MonoUploadState state;

  /// The part of the file that the server has at the start, from 0 to 1. The component does not change it: a change of the
  /// percentage is not a change of the value.
  final double progress;

  /// The reason for the state [MonoUploadState.refused].
  final MonoUploadProblem? problem;

  /// The value for the form, for example the id of the file on the server.
  final Object? value;

  /// True for a file that the component refused. It has no position in the sequence.
  bool get isRefused => state == MonoUploadState.refused;

  /// True for a file that is not complete.
  bool get isPending => state == MonoUploadState.uploading || state == MonoUploadState.processing;

  /// The same file in a different state.
  MonoUploadItem withState(
    MonoUploadState state, {
    MonoUploadFile? file,
    double progress = 0,
    MonoUploadProblem? problem,
    Object? value,
  }) => MonoUploadItem(
    id: id,
    file: file ?? this.file,
    state: state,
    progress: progress,
    problem: problem,
    value: value ?? this.value,
  );

  /// True when each file is ready, thus the user can continue. A refused file does not count, because a form does not send
  /// it.
  static bool areComplete(Iterable<MonoUploadItem> items) =>
      items.every((item) => item.isRefused || item.state == MonoUploadState.ready);
}

/// The limits of the files. Null removes a limit.
@immutable
final class MonoUploadLimits {
  /// The defaults are the limits of the language.
  const MonoUploadLimits({
    this.imageBytes = 15000000,
    this.videoBytes = 100000000,
    this.videoLength = const Duration(seconds: 60), // ignore-rule: a limit of the content, not a motion
    this.fileBytes,
    this.count,
  });

  /// The size of an image in bytes. 1 MB is 1 000 000 bytes.
  final int? imageBytes;

  /// The size of a video in bytes.
  final int? videoBytes;

  /// The length of a video. A part of a second more is permitted.
  final Duration? videoLength;

  /// The size of a file of a different type, in bytes.
  final int? fileBytes;

  /// The maximum number of files. With 1, no file has the label Cover.
  final int? count;

  /// The limit of the size for [kind].
  int? bytesOf(MonoUploadKind kind) => switch (kind) {
    MonoUploadKind.image => imageBytes,
    MonoUploadKind.video => videoBytes,
    MonoUploadKind.file => fileBytes,
  };

  /// The problem of a video that is too long.
  MonoUploadProblem? problemOfLength(Duration? length) => switch (videoLength) {
    final limit? when length != null && length.inSeconds > limit.inSeconds => MonoUploadProblem.tooLong(limit),
    _ => null,
  };
}

/// The types that a field takes, in the form of a file picker: `image/*`, `video/mp4`, or `.pdf`.
@immutable
final class UploadTypes {
  /// Reads [types]. An empty list permits each type.
  UploadTypes(List<String> types)
    : _all = types.any((type) => type == '*' || type == '*/*')
          ? const []
          : [for (final type in types) type.toLowerCase()];

  final List<String> _all;

  /// The types, for the message about a wrong type.
  Iterable<String> get list => _all;

  /// The kinds of the types.
  Set<MonoUploadKind> get kinds => _all.isEmpty
      ? MonoUploadKind.values.toSet()
      : {for (final type in _all) type.startsWith('.') ? MonoUploadFile(name: 'x$type').kind : _kindOf(type)};

  /// Tells if the field can use [file].
  bool accept(MonoUploadFile file) {
    if (_all.isEmpty) return true;
    final own = file._type;
    return _all.any(
      (type) => type.startsWith('.')
          ? file.name.toLowerCase().endsWith(type)
          : type.endsWith('/*')
          ? own.startsWith(type.substring(0, type.length - 1))
          : own == type,
    );
  }

  /// The problem that shows with no read of the file: the type, the size, and the length if the app gave it.
  MonoUploadProblem? problemOf(MonoUploadFile file, MonoUploadLimits limits) {
    if (!accept(file)) return const MonoUploadProblem.wrongType();
    final limit = limits.bytesOf(file.kind);
    if (limit != null && (file.size ?? 0) > limit) return MonoUploadProblem.tooLarge(limit);
    return file.kind == MonoUploadKind.video ? limits.problemOfLength(file.length) : null;
  }
}

/// What the app needs to open a file picker.
@immutable
final class MonoPickRequest {
  /// Describes the files.
  const MonoPickRequest({required this.types, this.room});

  /// The types in the form of a file picker, for example `image/*` or `.pdf`. An empty list is each type.
  final List<String> types;

  /// The number of files that the field can take now. Null is no limit.
  final int? room;

  /// True when the user can select more than one file.
  bool get multiple => room != 1;
}

/// Opens the file picker of the app and gives the files. An empty list or an exception: no file comes.
typedef MonoPickFiles = Future<List<MonoUploadFile>> Function(MonoPickRequest request);

/// Sends one file. The future ends when the file is ready. An exception is a failed upload.
typedef MonoUploadFunction = Future<MonoUploadResult?> Function(MonoUploadFile file, MonoUploadControls controls);

/// What an upload gives at its end.
@immutable
final class MonoUploadResult {
  /// Describes the result.
  const MonoUploadResult({this.value, this.preview});

  /// The value for the form, for example the id of the file on the server.
  final Object? value;

  /// The picture on the server. It replaces the picture of the device.
  final ImageProvider? preview;
}

/// The tools of one upload.
abstract interface class MonoUploadControls {
  /// True when the user removed the file or the field went away.
  bool get isCanceled;

  /// Ends when the user removes the file or when the field goes away. Stop the upload then.
  Future<void> get canceled;

  /// Tells the part of the file that the server has, from 0 to 1. At 1, the file shows Processing until the upload ends.
  void progress(double fraction);
}

/// The place for a drop. The widget of a drop package calls it, see `MonoFileUpload.dropAreaBuilder`.
abstract interface class MonoDropTarget {
  /// The user holds files above the field.
  void enter();

  /// The files went away with no drop.
  void leave();

  /// The user dropped [files].
  void drop(List<MonoUploadFile> files);
}

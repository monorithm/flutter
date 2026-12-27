import 'common_words.dart';

/// The words of the file upload. A name is the name of the file.
mixin FileUploadWords on CommonWords {
  /// The title of the area for a pointer, for files of each type.
  /// English: `Drag files here`.
  String get fileUploadDropFiles => 'Drag files here';

  /// The title of the area for a pointer, only for photos.
  /// English: `Drag photos here`.
  String get fileUploadDropPhotos => 'Drag photos here';

  /// The title of the area for a pointer, only for videos.
  /// English: `Drag videos here`.
  String get fileUploadDropVideos => 'Drag videos here';

  /// The title of the area for a pointer, for photos and videos.
  /// English: `Drag photos and videos here`.
  String get fileUploadDropPhotosAndVideos => 'Drag photos and videos here';

  /// The title of the area for touch, for files of each type.
  /// English: `Add files`.
  String get fileUploadAddFiles => 'Add files';

  /// The title of the area for touch, only for photos.
  /// English: `Add photos`.
  String get fileUploadAddPhotos => 'Add photos';

  /// The title of the area for touch, only for videos.
  /// English: `Add videos`.
  String get fileUploadAddVideos => 'Add videos';

  /// The title of the area for touch, for photos and videos.
  /// English: `Add photos and videos`.
  String get fileUploadAddPhotosAndVideos => 'Add photos and videos';

  /// The last tile, for files of each type.
  /// English: `Add file`.
  String get fileUploadAddFile => 'Add file';

  /// The last tile, only for photos.
  /// English: `Add photo`.
  String get fileUploadAddPhoto => 'Add photo';

  /// The last tile, only for videos.
  /// English: `Add video`.
  String get fileUploadAddVideo => 'Add video';

  /// The button that opens the list of the files.
  /// English: `Select files`.
  String get fileUploadSelect => 'Select files';

  /// Tells that the user can paste an image.
  /// English: `You can also paste an image.`
  String get fileUploadPaste => 'You can also paste an image.';

  /// The limit of an image. The size has its unit.
  /// English: `Images up to $size.`
  String fileUploadImageLimit(String size) => 'Images up to $size.';

  /// The limit of the size of a video.
  /// English: `Videos up to $size.`
  String fileUploadVideoLimit(String size) => 'Videos up to $size.';

  /// The limit of the length of a video, in seconds.
  /// English: `Videos up to $seconds second.` or `Videos up to $seconds seconds.`
  String fileUploadVideoTimeLimit(String seconds, int amount) =>
      amount == 1 ? 'Videos up to $seconds second.' : 'Videos up to $seconds seconds.';

  /// The limits of the length and of the size of a video.
  /// English: `Videos up to $seconds second and $size.` or `Videos up to $seconds seconds and $size.`
  String fileUploadVideoTimeAndSizeLimit(String seconds, int amount, String size) =>
      amount == 1 ? 'Videos up to $seconds second and $size.' : 'Videos up to $seconds seconds and $size.';

  /// The limit of a file.
  /// English: `Files up to $size.`
  String fileUploadFileLimit(String size) => 'Files up to $size.';

  /// The label of the first image.
  /// English: `Cover`.
  String get fileUploadCover => 'Cover';

  /// The activity after the upload, until the file is ready.
  /// English: `Processing`.
  String get fileUploadProcessing => 'Processing';

  /// The state of a failed upload.
  /// English: `Not uploaded`.
  String get fileUploadFailed => 'Not uploaded';

  /// The action that uploads the file again.
  /// The same as [commonRetry].
  String get fileUploadRetry => commonRetry;

  /// The action that removes the file.
  /// The same as [commonRemove].
  String get fileUploadRemove => commonRemove;

  /// The status while files are not complete.
  /// English: `Processing $count file. You can continue when it is complete.` or `Processing $count files. You can
  /// continue when they are complete.`
  String fileUploadPending(String count, int amount) => amount == 1
      ? 'Processing $count file. You can continue when it is complete.'
      : 'Processing $count files. You can continue when they are complete.';

  /// The name of the action that removes the file.
  /// The same as [commonRemoveName].
  String fileUploadRemoveName(String name) => commonRemoveName(name);

  /// The name of the action that stops the upload.
  /// English: `Cancel the upload of $name`.
  String fileUploadCancelName(String name) => 'Cancel the upload of $name';

  /// The name of the action that uploads the file again.
  /// English: `Try again: $name`.
  String fileUploadRetryName(String name) => 'Try again: $name';

  /// The name of the bar.
  /// English: `Uploading $name`.
  String fileUploadUploadingName(String name) => 'Uploading $name';

  /// The name of a file with its position. The default gives "front.jpg, 1 of 4".
  String fileUploadItem(String name, String position, String count) => '$name, $position of $count';

  /// How to move a file with a keyboard.
  /// English: `To move the file, select it. Then use the arrow keys and select it again, or select the file in its new
  /// position. Press Escape to cancel.`
  String get fileUploadMoveHelp =>
      'To move the file, select it. Then use the arrow keys and select it again, or select the file in its new position. Press Escape to cancel.';

  /// How to move a file on a device with no keyboard.
  /// English: `To move the file, select it, then select its new position.`
  String get fileUploadMoveTouchHelp => 'To move the file, select it, then select its new position.';

  /// The action of a screen reader that moves the file one position to the start.
  /// English: `Move to the previous position`.
  String get fileUploadMoveBefore => 'Move to the previous position';

  /// The action of a screen reader that moves the file one position to the end.
  /// English: `Move to the next position`.
  String get fileUploadMoveAfter => 'Move to the next position';

  /// The start of a move.
  /// English: `$name is selected. Position $position of $count. Select its new position.`
  String fileUploadPicked(String name, String position, String count) =>
      '$name is selected. Position $position of $count. Select its new position.';

  /// Each new position during a move.
  /// English: `$name, position $position of $count.`
  String fileUploadMoved(String name, String position, String count) => '$name, position $position of $count.';

  /// The end of a move.
  /// English: `$name is at position $position of $count.`
  String fileUploadPut(String name, String position, String count) => '$name is at position $position of $count.';

  /// A move that the user canceled.
  /// English: `$name is back at its first position.`
  String fileUploadCanceled(String name) => '$name is back at its first position.';

  /// The end of an upload.
  /// English: `$name is ready.`
  String fileUploadReady(String name) => '$name is ready.';

  /// An upload that failed.
  /// English: `$name did not upload. Try again.`
  String fileUploadNotUploaded(String name) => '$name did not upload. Try again.';

  /// The end of an upload, for a file with the same name as a different one.
  /// English: `$name, $position of $count, is ready.`
  String fileUploadReadyAt(String name, String position, String count) => '$name, $position of $count, is ready.';

  /// An upload that failed, for a file with the same name as a different one.
  /// English: `$name, $position of $count, did not upload. Try again.`
  String fileUploadNotUploadedAt(String name, String position, String count) =>
      '$name, $position of $count, did not upload. Try again.';

  /// The short problem of a file with a wrong type.
  /// English: `Wrong type`.
  String get fileUploadWrongType => 'Wrong type';

  /// The short problem of a file that is too large.
  /// English: `Too large`.
  String get fileUploadTooLarge => 'Too large';

  /// The short problem of a video that is too long.
  /// English: `Too long`.
  String get fileUploadTooLong => 'Too long';

  /// The type image in the list of the permitted types.
  /// English: `an image`.
  String get fileUploadAnImage => 'an image';

  /// The type video in the list of the permitted types.
  /// English: `a video`.
  String get fileUploadAVideo => 'a video';

  /// The type audio in the list of the permitted types.
  /// English: `an audio file`.
  String get fileUploadAnAudioFile => 'an audio file';

  /// The message about a wrong type. The types are a list, for example "PDF, JPG, or PNG".
  /// English: `$name has a type that you cannot use. Use $types.`
  String fileUploadTypeMessage(String name, String types) => '$name has a type that you cannot use. Use $types.';

  /// The message about an image that is too large.
  /// English: `$name is $size. The limit for an image is $limit.`
  String fileUploadImageSizeMessage(String name, String size, String limit) =>
      '$name is $size. The limit for an image is $limit.';

  /// The message about a video that is too large.
  /// English: `$name is $size. The limit for a video is $limit.`
  String fileUploadVideoSizeMessage(String name, String size, String limit) =>
      '$name is $size. The limit for a video is $limit.';

  /// The message about a file that is too large.
  /// English: `$name is $size. The limit for a file is $limit.`
  String fileUploadFileSizeMessage(String name, String size, String limit) =>
      '$name is $size. The limit for a file is $limit.';

  /// The message about a video that is too long. The two lengths are in seconds.
  /// English: `$name is $seconds seconds. The limit for a video is $limit seconds.`
  String fileUploadVideoTimeMessage(String name, String seconds, String limit) =>
      '$name is $seconds seconds. The limit for a video is $limit seconds.';

  /// The maximum number of the files.
  /// English: `The limit is $count file.` or `The limit is $count files.`
  String fileUploadCountLimit(String count, int amount) =>
      amount == 1 ? 'The limit is $count file.' : 'The limit is $count files.';

  /// The number of the files that the field did not add.
  /// English: `$count file was not added.` or `$count files were not added.`
  String fileUploadNotAdded(String count, int amount) =>
      amount == 1 ? '$count file was not added.' : '$count files were not added.';
}

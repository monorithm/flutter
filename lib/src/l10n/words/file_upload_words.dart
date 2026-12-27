import 'common_words.dart';

/// The words of the file upload. A name is the name of the file.
mixin FileUploadWords on CommonWords {
  /// The title of the area for a pointer, for files of each type.
  String get fileUploadDropFiles => 'Drag files here';

  /// The title of the area for a pointer, only for photos.
  String get fileUploadDropPhotos => 'Drag photos here';

  /// The title of the area for a pointer, only for videos.
  String get fileUploadDropVideos => 'Drag videos here';

  /// The title of the area for a pointer, for photos and videos.
  String get fileUploadDropPhotosAndVideos => 'Drag photos and videos here';

  /// The title of the area for touch, for files of each type.
  String get fileUploadAddFiles => 'Add files';

  /// The title of the area for touch, only for photos.
  String get fileUploadAddPhotos => 'Add photos';

  /// The title of the area for touch, only for videos.
  String get fileUploadAddVideos => 'Add videos';

  /// The title of the area for touch, for photos and videos.
  String get fileUploadAddPhotosAndVideos => 'Add photos and videos';

  /// The last tile, for files of each type.
  String get fileUploadAddFile => 'Add file';

  /// The last tile, only for photos.
  String get fileUploadAddPhoto => 'Add photo';

  /// The last tile, only for videos.
  String get fileUploadAddVideo => 'Add video';

  /// The button that opens the list of the files.
  String get fileUploadSelect => 'Select files';

  /// Tells that the user can paste an image.
  String get fileUploadPaste => 'You can also paste an image.';

  /// The limit of an image. The size has its unit.
  String fileUploadImageLimit(String size) => 'Images up to $size.';

  /// The limit of the size of a video.
  String fileUploadVideoLimit(String size) => 'Videos up to $size.';

  /// The limit of the length of a video, in seconds.
  String fileUploadVideoTimeLimit(String seconds, int amount) =>
      amount == 1 ? 'Videos up to $seconds second.' : 'Videos up to $seconds seconds.';

  /// The limits of the length and of the size of a video.
  String fileUploadVideoTimeAndSizeLimit(String seconds, int amount, String size) =>
      amount == 1 ? 'Videos up to $seconds second and $size.' : 'Videos up to $seconds seconds and $size.';

  /// The limit of a file.
  String fileUploadFileLimit(String size) => 'Files up to $size.';

  /// The label of the first image.
  String get fileUploadCover => 'Cover';

  /// The activity after the upload, until the file is ready.
  String get fileUploadProcessing => 'Processing';

  /// The state of a failed upload.
  String get fileUploadFailed => 'Not uploaded';

  /// The action that uploads the file again.
  String get fileUploadRetry => commonRetry;

  /// The action that removes the file.
  String get fileUploadRemove => commonRemove;

  /// The status while files are not complete.
  String fileUploadPending(String count, int amount) => amount == 1
      ? 'Processing $count file. You can continue when it is complete.'
      : 'Processing $count files. You can continue when they are complete.';

  /// The name of the action that removes the file.
  String fileUploadRemoveName(String name) => commonRemoveName(name);

  /// The name of the action that stops the upload.
  String fileUploadCancelName(String name) => 'Cancel the upload of $name';

  /// The name of the action that uploads the file again.
  String fileUploadRetryName(String name) => 'Try again: $name';

  /// The name of the bar.
  String fileUploadUploadingName(String name) => 'Uploading $name';

  /// The name of a file with its position. The default gives "front.jpg, 1 of 4".
  String fileUploadItem(String name, String position, String count) => '$name, $position of $count';

  /// How to move a file with a keyboard.
  String get fileUploadMoveHelp =>
      'To move the file, select it. Then use the arrow keys and select it again, or select the file in its new position. Press Escape to cancel.';

  /// How to move a file on a device with no keyboard.
  String get fileUploadMoveTouchHelp => 'To move the file, select it, then select its new position.';

  /// The action of a screen reader that moves the file one position to the start.
  String get fileUploadMoveBefore => 'Move to the previous position';

  /// The action of a screen reader that moves the file one position to the end.
  String get fileUploadMoveAfter => 'Move to the next position';

  /// The start of a move.
  String fileUploadPicked(String name, String position, String count) =>
      '$name is selected. Position $position of $count. Select its new position.';

  /// Each new position during a move.
  String fileUploadMoved(String name, String position, String count) => '$name, position $position of $count.';

  /// The end of a move.
  String fileUploadPut(String name, String position, String count) => '$name is at position $position of $count.';

  /// A move that the user canceled.
  String fileUploadCanceled(String name) => '$name is back at its first position.';

  /// The end of an upload.
  String fileUploadReady(String name) => '$name is ready.';

  /// An upload that failed.
  String fileUploadNotUploaded(String name) => '$name did not upload. Try again.';

  /// The end of an upload, for a file with the same name as a different one.
  String fileUploadReadyAt(String name, String position, String count) => '$name, $position of $count, is ready.';

  /// An upload that failed, for a file with the same name as a different one.
  String fileUploadNotUploadedAt(String name, String position, String count) =>
      '$name, $position of $count, did not upload. Try again.';

  /// The short problem of a file with a wrong type.
  String get fileUploadWrongType => 'Wrong type';

  /// The short problem of a file that is too large.
  String get fileUploadTooLarge => 'Too large';

  /// The short problem of a video that is too long.
  String get fileUploadTooLong => 'Too long';

  /// The type image in the list of the permitted types.
  String get fileUploadAnImage => 'an image';

  /// The type video in the list of the permitted types.
  String get fileUploadAVideo => 'a video';

  /// The type audio in the list of the permitted types.
  String get fileUploadAnAudioFile => 'an audio file';

  /// The message about a wrong type. The types are a list, for example "PDF, JPG, or PNG".
  String fileUploadTypeMessage(String name, String types) => '$name has a type that you cannot use. Use $types.';

  /// The message about an image that is too large.
  String fileUploadImageSizeMessage(String name, String size, String limit) =>
      '$name is $size. The limit for an image is $limit.';

  /// The message about a video that is too large.
  String fileUploadVideoSizeMessage(String name, String size, String limit) =>
      '$name is $size. The limit for a video is $limit.';

  /// The message about a file that is too large.
  String fileUploadFileSizeMessage(String name, String size, String limit) =>
      '$name is $size. The limit for a file is $limit.';

  /// The message about a video that is too long. The two lengths are in seconds.
  String fileUploadVideoTimeMessage(String name, String seconds, String limit) =>
      '$name is $seconds seconds. The limit for a video is $limit seconds.';

  /// The maximum number of the files.
  String fileUploadCountLimit(String count, int amount) =>
      amount == 1 ? 'The limit is $count file.' : 'The limit is $count files.';

  /// The number of the files that the field did not add.
  String fileUploadNotAdded(String count, int amount) =>
      amount == 1 ? '$count file was not added.' : '$count files were not added.';
}

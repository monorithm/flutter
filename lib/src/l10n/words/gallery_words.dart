import 'common_words.dart';

/// The words of the gallery.
mixin GalleryWords on CommonWords {
  /// The name of a photo that has no text of its own. The default gives "Travel bag, photo 2 of 6".
  String galleryAlt(String title, String position, String count) => '$title, photo $position of $count';

  /// The name of a thumbnail, and the position after the text of a photo.
  /// English: `Photo $position of $count`.
  String galleryPhoto(String position, String count) => 'Photo $position of $count';

  /// The counter on the screen. The default gives "2 / 6".
  String galleryCounter(String position, String count) => '$position / $count';

  /// The action that shows the photo before.
  /// English: `Previous photo`.
  String get galleryPrevious => 'Previous photo';

  /// The action that shows the photo after.
  /// English: `Next photo`.
  String get galleryNext => 'Next photo';

  /// The action that opens the viewer.
  /// English: `Open the full-screen viewer`.
  String get galleryExpand => 'Open the full-screen viewer';

  /// The action that closes the viewer.
  /// English: `Close the full-screen viewer`.
  String get galleryClose => 'Close the full-screen viewer';

  /// The action that makes the photo larger.
  /// English: `Zoom in`.
  String get galleryZoomIn => 'Zoom in';

  /// The action that makes the photo smaller.
  /// English: `Zoom out`.
  String get galleryZoomOut => 'Zoom out';

  /// The activity while a photo loads.
  /// The same as [commonLoading].
  String get galleryLoading => commonLoading;

  /// The problem of a photo that cannot load.
  /// English: `Cannot show the image`.
  String get galleryFailed => 'Cannot show the image';

  /// The action that loads the photo again.
  /// The same as [commonRetry].
  String get galleryRetry => commonRetry;
}

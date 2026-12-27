import 'common_words.dart';

/// The words of the document viewer.
mixin DocumentViewerWords on CommonWords {
  /// The name of a page.
  /// English: `Page $position of $count`.
  String documentViewerPage(String position, String count) => 'Page $position of $count';

  /// The counter on the screen. The default gives "1 / 3".
  String documentViewerCounter(String position, String count) => '$position / $count';

  /// The name of the area with the pages.
  /// English: `Pages`.
  String get documentViewerPages => 'Pages';

  /// The action that makes the page larger.
  /// English: `Zoom in`.
  String get documentViewerZoomIn => 'Zoom in';

  /// The action that makes the page smaller.
  /// English: `Zoom out`.
  String get documentViewerZoomOut => 'Zoom out';

  /// The action that downloads the document.
  /// English: `Download`.
  String get documentViewerDownload => 'Download';

  /// The action that shares the document.
  /// English: `Share`.
  String get documentViewerShare => 'Share';

  /// The name of the close button.
  /// The same as [commonClose].
  String get documentViewerClose => commonClose;

  /// The activity while a page loads.
  /// The same as [commonLoading].
  String get documentViewerLoading => commonLoading;

  /// The problem of a document that cannot load.
  /// English: `Cannot show the document`.
  String get documentViewerFailed => 'Cannot show the document';

  /// The problem of one page that cannot load.
  /// English: `Cannot show the page`.
  String get documentViewerPageFailed => 'Cannot show the page';

  /// The action that loads the document or the page again.
  /// The same as [commonRetry].
  String get documentViewerRetry => commonRetry;
}

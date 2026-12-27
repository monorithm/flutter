import 'common_words.dart';

/// The words of the document viewer.
mixin DocumentViewerWords on CommonWords {
  /// The name of a page.
  String documentViewerPage(String position, String count) => 'Page $position of $count';

  /// The counter on the screen. The default gives "1 / 3".
  String documentViewerCounter(String position, String count) => '$position / $count';

  /// The name of the area with the pages.
  String get documentViewerPages => 'Pages';

  /// The action that makes the page larger.
  String get documentViewerZoomIn => 'Zoom in';

  /// The action that makes the page smaller.
  String get documentViewerZoomOut => 'Zoom out';

  /// The action that downloads the document.
  String get documentViewerDownload => 'Download';

  /// The action that shares the document.
  String get documentViewerShare => 'Share';

  /// The name of the close button.
  String get documentViewerClose => commonClose;

  /// The activity while a page loads.
  String get documentViewerLoading => commonLoading;

  /// The problem of a document that cannot load.
  String get documentViewerFailed => 'Cannot show the document';

  /// The problem of one page that cannot load.
  String get documentViewerPageFailed => 'Cannot show the page';

  /// The action that loads the document or the page again.
  String get documentViewerRetry => commonRetry;
}

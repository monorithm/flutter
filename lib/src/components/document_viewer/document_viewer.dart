import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../base/modal_surface.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'document_page.dart';
import 'document_view.dart';

export 'document_page.dart' show MonoDocumentPage;

/// Different texts of one document viewer. Null gives the text of the package.
@immutable
final class MonoDocumentViewerMessages {
  /// Makes the texts.
  const MonoDocumentViewerMessages({
    this.page,
    this.counter,
    this.pages,
    this.zoomIn,
    this.zoomOut,
    this.download,
    this.share,
    this.close,
    this.loading,
    this.failed,
    this.pageFailed,
    this.retry,
  });

  /// The name of a page, for example "Page 2 of 3".
  final String Function(String position, String count)? page;

  /// The counter on the screen, for example "2 / 3".
  final String Function(String position, String count)? counter;

  /// The name of the area with the pages.
  final String? pages;

  /// The name of the action that makes the pages larger.
  final String? zoomIn;

  /// The name of the action that makes the pages smaller.
  final String? zoomOut;

  /// The name of the action that gets the file.
  final String? download;

  /// The name of the action that shares the file.
  final String? share;

  /// The name of the action that closes the viewer.
  final String? close;

  /// The activity while the app gets the document.
  final String? loading;

  /// The problem of a document that cannot load.
  final String? failed;

  /// The problem of a page that cannot load.
  final String? pageFailed;

  /// The action that loads the document or the page again.
  final String? retry;
}

/// Opens a document in the app, for example a statement or a contract. The future completes when the viewer closes.
///
/// ```dart
/// await showMonoDocumentViewer(
///   context: context,
///   name: 'yearly-statement-2026.pdf',
///   loadPages: () async {
///     final pages = await api.pagesOf(statement);
///     return [for (final page in pages) MonoDocumentPage.image(NetworkImage(page.url), size: page.size)];
///   },
///   onDownload: () => api.download(statement),
///   onShare: (origin) => share(statement, origin),
/// );
/// ```
///
/// In a window of 768 px or more, the viewer is a dialog. In a narrower window, it fills the screen.
///
/// - [name] is the file name with its extension. It is the title.
/// - [loadPages] gives the pages. The viewer calls it before it opens, and again at Try again. It never calls it in a build,
///   thus your app can change its state in it. While its future is open, a spinner shows. An exception or a list with no pages
///   shows that the document cannot load. A page that cannot load does its own second attempt.
/// - [onDownload] gets the file: the action Download in a window of 768 px or more. [onShare] opens the share sheet of the
///   platform: the action Share in a narrower window. It gets the place of the button, because a share sheet on an iPad
///   points to it. With only one of the two, this one shows in each window.
///
/// The package does not read PDF files. Draw each page with a PDF package of your app in a [MonoDocumentPage.builder], which gets
/// the zoom, or get the pages as images from your server.
///
/// Only the pages near the part that shows are in the memory, thus a document can have many pages.
///
/// For photos with no document, use the gallery.
Future<void> showMonoDocumentViewer({
  required BuildContext context,
  required String name,
  required FutureOr<List<MonoDocumentPage>> Function() loadPages,
  VoidCallback? onDownload,
  void Function(Rect origin)? onShare,
  Locale? locale,
  MonoDocumentViewerMessages messages = const MonoDocumentViewerMessages(),
  bool useRootNavigator = true,
  RouteSettings? settings,
}) {
  final mono = context.mono;
  final area = FocusNode(debugLabel: 'pages of the document');
  final answer = askForPages(loadPages);
  return showModalSurface<void>(
    context: context,
    source: 'document-viewer',
    initialFocusNode: area,
    useRootNavigator: useRootNavigator,
    settings: settings,
    fills: (context) => MediaQuery.sizeOf(context).width < DocumentViewerGeometry(context.mono).narrowBelowWidth,
    motion: ModalMotion(
      enter: mono.duration.base,
      exit: mono.duration.fast,
      enterCurve: mono.easing.easeOut,
      exitCurve: mono.easing.easeIn,
    ),
    builder: (context, animation) => DocumentView(
      name: name,
      answer: answer,
      loadPages: loadPages,
      onDownload: onDownload,
      onShare: onShare,
      locale: locale,
      messages: messages,
      areaNode: area,
      animation: animation,
    ),
  ).whenComplete(() => WidgetsBinding.instance.addPostFrameCallback((_) => area.dispose()));
}

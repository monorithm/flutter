import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/image_states.dart';
import '../../base/spinner.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/direction.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';

/// One page of the document: an image, or a widget of the app.
@immutable
final class MonoDocumentPage {
  /// A page as an image.
  ///
  /// Give the [size] when you know it: the page then has its place before it loads. Only the ratio of the size counts.
  const MonoDocumentPage.image(ImageProvider this.image, {this.alt, this.size}) : child = null, textDirection = null;

  /// A page that the app draws, for example with a PDF package, or a table with real text.
  ///
  /// The [child] gets the width of the page at 100 %, and it can be higher than the others. The zoom makes the full page
  /// larger, thus the lines do not break again. The viewer builds the child when the page comes near, and then keeps it.
  const MonoDocumentPage.rendered(Widget this.child, {String? label, this.textDirection})
    : alt = label,
      image = null,
      size = null;

  /// The image, or null for a rendered page.
  final ImageProvider? image;

  /// The widget, or null for an image.
  final Widget? child;

  /// The text for a screen reader after the position, for example "Page 2 of 3, Table of the costs".
  final String? alt;

  /// The size of the image in pixels.
  final Size? size;

  /// The direction of a rendered page. Null: its first text gives the direction, not the layout of the app.
  final TextDirection? textDirection;
}

/// A page in the area.
class DocumentPage extends StatelessWidget {
  /// Shows [page].
  const DocumentPage({
    super.key,
    required this.page,
    required this.name,
    required this.failed,
    required this.retry,
    required this.rest,
    required this.zoom,
    required this.isNear,
    required this.onRetry,
  });

  /// The page.
  final MonoDocumentPage page;

  /// The name for a screen reader, the text of the problem, and the action after it.
  final String name, failed, retry;

  /// The width at 100 %, and the zoom at the end of a motion.
  final double rest, zoom;

  /// False: the page is far from the part that shows.
  final bool isNear;

  /// Called before the page loads again, thus the focus stays in the viewer.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final image = page.image;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      image: image != null,
      label: name,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DocumentViewerGeometry(mono).pageRadius),
        child: ColoredBox(
          color: mono.color.surface,
          child: image == null ? _Rendered(this) : _Photo(this, image: image),
        ),
      ),
    );
  }
}

class _Photo extends StatefulWidget {
  const _Photo(this.view, {required this.image});

  final DocumentPage view;
  final ImageProvider image;

  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  ImageState _state = ImageState.loading;
  int _attempt = 0;

  /// The ratio of the image that loaded.
  double? _ratio;

  @override
  void didUpdateWidget(_Photo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image == widget.image) return;
    _state = ImageState.loading;
    _ratio = null;
  }

  void _onState(ImageState state) => setState(() {
    _state = state;
    if (state == ImageState.loaded) _ratio = _found ?? _ratio;
  });

  double? get _found {
    double? ratio;
    void visit(RenderObject object) {
      if (object case RenderImage(:final image?)) ratio = image.width / image.height;
      object.visitChildren(visit);
    }

    context.findRenderObject()?.visitChildren(visit);
    return ratio;
  }

  void _retry() {
    widget.view.onRetry();
    setState(() {
      _state = ImageState.loading;
      _attempt++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final size = view.page.size;
    final ratio = _ratio ?? (size == null || size.isEmpty ? context.mono.ratio.portrait : size.aspectRatio);
    if (_state == ImageState.failed) {
      return Stack(
        fit: StackFit.passthrough,
        alignment: Alignment.center,
        children: [
          AspectRatio(aspectRatio: ratio),
          DocumentProblem(text: view.failed, retry: view.retry, onRetry: _retry),
        ],
      );
    }
    return AspectRatio(
      aspectRatio: ratio,
      // An image that is far away gives its memory back.
      child: !view.isNear
          ? null
          : Stack(
              fit: StackFit.expand,
              children: [
                ImageStates(
                  image: widget.image,
                  fit: BoxFit.contain,
                  box: Size(view.rest, view.rest / ratio) * view.zoom,
                  retryCount: _attempt,
                  onStateChanged: _onState,
                  placeholder: (context, state) => const SizedBox.expand(),
                ),
                if (_state == ImageState.loading) const Center(child: ExcludeSemantics(child: _Wait())),
              ],
            ),
    );
  }
}

class _Wait extends StatelessWidget {
  const _Wait();

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Spinner(size: DocumentViewerGeometry(mono).messageSign, color: mono.color.fg2);
  }
}

class _Rendered extends StatefulWidget {
  const _Rendered(this.view);

  final DocumentPage view;

  @override
  State<_Rendered> createState() => _RenderedState();
}

class _RenderedState extends State<_Rendered> {
  bool _isBuilt = false;

  /// The direction of the first text of the page.
  TextDirection? _found;

  void _find() {
    if (!mounted || _found != null) return;
    String? first;
    void visit(RenderObject object) {
      if (first != null) return;
      if (object is RenderParagraph) {
        final text = object.text.toPlainText(includePlaceholders: false);
        // A text with no letter has no direction.
        if (directionOf(text) == directionOf(text, TextDirection.rtl)) first = text;
      }
      object.visitChildren(visit);
    }

    context.findRenderObject()?.visitChildren(visit);
    if (first case final text?) {
      final found = directionOf(text);
      if (found != Directionality.of(context)) setState(() => _found = found);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final view = widget.view;
    final ratio = mono.ratio.portrait;
    if (!_isBuilt) {
      if (!view.isNear) return AspectRatio(aspectRatio: ratio);
      _isBuilt = true;
      if (view.page.textDirection == null) WidgetsBinding.instance.addPostFrameCallback((_) => _find());
    }
    return FittedBox(
      fit: BoxFit.fitWidth,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: view.rest, maxWidth: view.rest, minHeight: view.rest / ratio),
        child: Directionality(
          textDirection: view.page.textDirection ?? _found ?? Directionality.of(context),
          child: DefaultTextStyle(
            style: textStyleOf(context, MonoTextSize.body, color: mono.color.fg),
            child: view.page.child!,
          ),
        ),
      ),
    );
  }
}

/// The text and the action of a document or of a page that cannot load.
class DocumentProblem extends StatelessWidget {
  /// Shows [text], and [retry] when there is a second attempt.
  const DocumentProblem({super.key, required this.text, required this.retry, required this.onRetry});

  /// The problem and the action.
  final String text, retry;

  /// The second attempt.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DocumentViewerGeometry(mono);
    return Padding(
      padding: EdgeInsets.all(geometry.pagesPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.messageGap,
        children: [
          ExcludeSemantics(
            child: MonoIcon(MonoIcons.error, size: geometry.messageSign, color: mono.color.fg2),
          ),
          Text(
            text,
            textAlign: TextAlign.center,
            style: textStyleOf(context, MonoTextSize.small, color: mono.color.fg2),
          ),
          MonoButton(
            size: MonoButtonSize.sm,
            variant: MonoButtonVariant.outline,
            onPressed: onRetry,
            child: Text(retry),
          ),
        ],
      ),
    );
  }
}

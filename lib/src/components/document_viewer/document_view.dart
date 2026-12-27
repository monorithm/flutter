import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/file_name.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/spinner.dart';
import '../../base/text_style.dart';
import '../../base/zoom.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../icon_button/icon_button.dart';
import 'document_area.dart';
import 'document_page.dart';
import 'document_viewer.dart';

/// The content of the route: the surface, the header, and the pages.
class DocumentView extends StatefulWidget {
  /// Makes the viewer.
  const DocumentView({
    super.key,
    required this.name,
    required this.loadPages,
    required this.onDownload,
    required this.onShare,
    required this.locale,
    required this.messages,
    required this.areaNode,
    required this.animation,
  });

  /// The file name.
  final String name;

  /// Gets the pages.
  final FutureOr<List<MonoDocumentPage>> Function() loadPages;

  /// The action Download.
  final VoidCallback? onDownload;

  /// The action Share.
  final void Function(Rect origin)? onShare;

  /// The locale of the digits.
  final Locale? locale;

  /// The texts of the app.
  final MonoDocumentViewerMessages messages;

  /// The focus of the pages.
  final FocusNode areaNode;

  /// The animation of the route.
  final Animation<double> animation;

  @override
  State<DocumentView> createState() => _DocumentViewState();
}

class _DocumentViewState extends State<DocumentView> {
  final GlobalKey<DocumentAreaState> _area = GlobalKey();

  // The actions keep their focus when a turn of the device changes the header.
  final GlobalKey _close = GlobalKey();
  final GlobalKey _zoomGroup = GlobalKey();
  final GlobalKey _share = GlobalKey();

  List<MonoDocumentPage> _pages = const [];
  bool _failed = false;
  int _attempt = 0;
  int _index = 0;
  double _zoom = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final attempt = ++_attempt;
    final FutureOr<List<MonoDocumentPage>> answer;
    try {
      answer = widget.loadPages();
    } on Object catch (error, stack) {
      return _onError(attempt, error, stack);
    }
    if (answer is List<MonoDocumentPage>) return _onPages(attempt, answer);
    unawaited(
      answer.then(
        (pages) => _onPages(attempt, pages),
        onError: (Object error, StackTrace stack) => _onError(attempt, error, stack),
      ),
    );
  }

  void _onPages(int attempt, List<MonoDocumentPage> pages) {
    if (!mounted || attempt != _attempt) return;
    if (pages.isEmpty) return _fail();
    setState(() => _pages = pages);
  }

  void _onError(int attempt, Object error, StackTrace stack) {
    // An exception is the answer "no document". An error is a defect in the code of the app.
    if (error is Error) {
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'monorithm_ui'));
    }
    if (mounted && attempt == _attempt) _fail();
  }

  void _fail() {
    setState(() => _failed = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) announce(context, _words.failed);
    });
  }

  void _retry() {
    widget.areaNode.requestFocus();
    setState(() => _failed = false);
    _load();
  }

  int get _count => _failed ? 0 : _pages.length;

  /// The texts of the app, or those of the package.
  ({
    String Function(int index) page,
    String counter,
    String pages,
    String zoomIn,
    String zoomOut,
    String download,
    String share,
    String close,
    String loading,
    String failed,
    String pageFailed,
    String retry,
  })
  get _words {
    final own = widget.messages;
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context, locale: widget.locale);
    final count = formats.number(_count);
    String page(int index) => (own.page ?? words.documentViewerPage)(formats.number(index + 1), count);
    return (
      page: page,
      counter: (own.counter ?? words.documentViewerCounter)(formats.number(_index + 1), count),
      pages: own.pages ?? words.documentViewerPages,
      zoomIn: own.zoomIn ?? words.documentViewerZoomIn,
      zoomOut: own.zoomOut ?? words.documentViewerZoomOut,
      download: own.download ?? words.documentViewerDownload,
      share: own.share ?? words.documentViewerShare,
      close: own.close ?? words.documentViewerClose,
      loading: own.loading ?? words.documentViewerLoading,
      failed: own.failed ?? words.documentViewerFailed,
      pageFailed: own.pageFailed ?? words.documentViewerPageFailed,
      retry: own.retry ?? words.documentViewerRetry,
    );
  }

  String _percent(double zoom) => MonoFormats.of(context, locale: widget.locale).percent(zoom);

  void _changeZoom(double Function(DocumentAreaState area) change) {
    if (_area.currentState case final area?) announce(context, _percent(change(area)));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    final area = _area.currentState;
    if (event is KeyUpEvent || area == null) return KeyEventResult.ignored;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) return KeyEventResult.ignored;
    // A field in a rendered page keeps its keys.
    if (primaryFocus?.context?.findAncestorStateOfType<EditableTextState>() != null) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.pageDown || LogicalKeyboardKey.pageUp:
        final to = area.turn(event.logicalKey == LogicalKeyboardKey.pageDown ? 1 : -1);
        if (to == null) {
          area.scrollWith(event.logicalKey, isShift: false);
        } else {
          announce(context, _words.page(to));
        }
      case LogicalKeyboardKey.add || LogicalKeyboardKey.equal || LogicalKeyboardKey.numpadAdd:
        _changeZoom((area) => area.larger());
      case LogicalKeyboardKey.minus || LogicalKeyboardKey.numpadSubtract:
        _changeZoom((area) => area.smaller());
      case LogicalKeyboardKey.digit0 || LogicalKeyboardKey.numpad0:
        _changeZoom((area) => area.reset());
      case final key:
        final isScroll = widget.areaNode.hasPrimaryFocus && area.scrollWith(key, isShift: keyboard.isShiftPressed);
        return isScroll ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _onShare() {
    final box = _share.currentContext?.findRenderObject();
    widget.onShare?.call(box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : Rect.zero);
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DocumentViewerGeometry(mono);
    final media = MediaQuery.of(context);
    final isNarrow = media.size.width < geometry.narrowBelowWidth;
    final bars = media.padding;
    final keyboard = media.viewInsets.bottom;
    final inset = geometry.dialogInset;
    final corners = BorderRadius.circular(isNarrow ? 0 : mono.radius.lg);
    // The two forms have the same tree, thus the pages stay when the user turns the device.
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      role: SemanticsRole.dialog,
      label: widget.name,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: FadeTransition(
          opacity: widget.animation,
          child: Padding(
            padding: isNarrow
                ? EdgeInsets.only(bottom: keyboard)
                : EdgeInsets.fromLTRB(
                    math.max(inset, bars.left),
                    math.max(inset, bars.top),
                    math.max(inset, bars.right),
                    math.max(inset, math.max(bars.bottom, keyboard)),
                  ),
            child: Center(
              child: ScaleTransition(
                scale: isNarrow || reducedMotionOf(context)
                    ? const AlwaysStoppedAnimation(1)
                    : Tween<double>(begin: mono.scale.dialogIn, end: 1).animate(widget.animation),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isNarrow ? double.infinity : geometry.dialogWidth),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: isNarrow ? mono.color.bg : mono.color.raised,
                      borderRadius: corners,
                      boxShadow: isNarrow ? null : mono.shadow.overlay,
                    ),
                    child: ClipRRect(
                      borderRadius: corners,
                      child: Padding(
                        padding: isNarrow ? bars.copyWith(top: 0, bottom: 0) : EdgeInsets.zero,
                        child: DefaultTextStyle(
                          style: textStyleOf(context, MonoTextSize.body, color: mono.color.fg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _header(context, isNarrow: isNarrow, top: isNarrow ? bars.top : 0),
                              Expanded(
                                child: _body(
                                  context,
                                  isNarrow: isNarrow,
                                  bottom: isNarrow && keyboard == 0 ? bars.bottom : 0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, {required bool isNarrow, required double top}) {
    final mono = context.mono;
    final geometry = DocumentViewerGeometry(mono);
    final words = _words;
    final (onDownload, onShare) = (widget.onDownload, widget.onShare);
    final shares = onShare != null && (isNarrow || onDownload == null);
    final gap = isNarrow ? geometry.narrowHeaderGap : geometry.headerGap;
    final digits = textStyleOf(context, MonoTextSize.caption, code: true, tabular: true);
    final close = MonoIconButton(
      key: _close,
      label: words.close,
      icon: const MonoIcon(MonoIcons.close),
      onPressed: () => Navigator.of(context).maybePop(),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: mono.color.lineSubtle, width: geometry.headerLine),
        ),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: isNarrow ? geometry.narrowHeaderHeight + top : geometry.headerHeight),
        child: Padding(
          padding: isNarrow
              ? EdgeInsets.fromLTRB(
                  geometry.narrowHeaderPadding,
                  top,
                  geometry.narrowHeaderPadding,
                  geometry.headerLine,
                )
              : EdgeInsetsDirectional.fromSTEB(
                  geometry.headerPaddingStart,
                  0,
                  geometry.headerPaddingEnd,
                  geometry.headerLine,
                ),
          child: Row(
            spacing: gap,
            children: [
              if (isNarrow) close,
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(
                          end: isNarrow && onShare == null && onDownload == null ? geometry.narrowPagesPadding : 0,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FileName(
                            widget.name,
                            style: textStyleOf(
                              context,
                              MonoTextSize.body,
                              color: mono.color.fgStrong,
                              weight: mono.fontWeight.strong,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_count > 0 && !isNarrow)
                      Padding(
                        padding: EdgeInsetsDirectional.only(start: gap),
                        child: ExcludeSemantics(
                          child: Text(
                            words.counter,
                            textDirection: directionOf(words.counter),
                            maxLines: 1,
                            style: digits.copyWith(color: mono.color.fgMuted),
                          ),
                        ),
                      ),
                    _ZoomGroup(
                      key: _zoomGroup,
                      always: !isNarrow,
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(start: gap),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: geometry.headerGap,
                          children: [
                            MonoIconButton(
                              label: words.zoomOut,
                              icon: const MonoIcon(MonoIcons.minus),
                              onPressed: _count > 0 && _zoom > 1 ? () => _changeZoom((area) => area.smaller()) : null,
                            ),
                            Text(
                              _percent(_zoom),
                              textDirection: directionOf(_percent(_zoom)),
                              maxLines: 1,
                              style: digits.copyWith(color: mono.color.fg2),
                            ),
                            MonoIconButton(
                              label: words.zoomIn,
                              icon: const MonoIcon(MonoIcons.plus),
                              onPressed: _count > 0 && _zoom < Zoom.max
                                  ? () => _changeZoom((area) => area.larger())
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (shares)
                MonoIconButton(
                  key: _share,
                  label: words.share,
                  icon: const MonoIcon(MonoIcons.share),
                  onPressed: _onShare,
                )
              else if (onDownload != null)
                MonoIconButton(label: words.download, icon: const MonoIcon(MonoIcons.download), onPressed: onDownload),
              if (!isNarrow) close,
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, {required bool isNarrow, required double bottom}) {
    final mono = context.mono;
    final geometry = DocumentViewerGeometry(mono);
    final words = _words;
    final count = _count;
    final counterHeight = math.max(
      geometry.narrowCounterHeight,
      MediaQuery.textScalerOf(context).scale(mono.metrics(MonoTextSize.micro).lineHeight),
    );
    final edge = isNarrow ? geometry.narrowPagesPadding : geometry.pagesPadding;
    final Widget content;
    if (_failed) {
      content = Center(
        child: SingleChildScrollView(
          primary: false,
          child: DocumentProblem(text: words.failed, retry: words.retry, onRetry: _retry),
        ),
      );
    } else if (count == 0) {
      content = Center(
        child: Semantics(
          container: true,
          label: words.loading,
          child: Spinner(size: geometry.messageSign, color: mono.color.fg2),
        ),
      );
    } else {
      content = DocumentArea(
        key: _area,
        count: count,
        focusNode: widget.areaNode,
        // The counter of the full screen does not cover the end of the last page.
        padding: EdgeInsets.all(edge)
            .copyWith(bottom: isNarrow ? 2 * geometry.narrowCounterInset + counterHeight + bottom : null),
        onIndex: (index) => setState(() => _index = index),
        onZoom: (zoom) => setState(() => _zoom = zoom),
        pageBuilder: (context, i, {required rest, required zoom, required isNear}) {
          final page = _pages[i];
          final position = words.page(i);
          return DocumentPage(
            page: page,
            name: page.alt == null ? position : '$position, ${page.alt}',
            failed: words.pageFailed,
            retry: words.retry,
            rest: rest,
            zoom: zoom,
            isNear: isNear,
            onRetry: widget.areaNode.requestFocus,
          );
        },
      );
    }
    return DocumentRing(
      focusNode: widget.areaNode,
      label: words.pages,
      above: count == 0 || !isNarrow
          ? null
          : Positioned(
              left: 0,
              right: 0,
              bottom: geometry.narrowCounterInset + bottom,
              child: Center(child: _Counter(words.counter, height: counterHeight)),
            ),
      child: ColoredBox(color: mono.color.selected, child: content),
    );
  }
}

/// The counter above the pages in the full screen.
class _Counter extends StatelessWidget {
  const _Counter(this.text, {required this.height});

  final String text;
  final double height;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: mono.color.mediaScrim,
            borderRadius: BorderRadius.circular(mono.radius.full),
          ),
          child: SizedBox(
            height: height,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: DocumentViewerGeometry(mono).narrowCounterPadding),
              child: Center(
                widthFactor: 1,
                child: Text(
                  text,
                  // Digits with no letter keep their sequence in each layout.
                  textDirection: directionOf(text),
                  maxLines: 1,
                  softWrap: false,
                  style: textStyleOf(
                    context,
                    MonoTextSize.micro,
                    color: mono.color.mediaFg,
                    weight: mono.fontWeight.strong,
                    tabular: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The zoom actions. In the full screen, they show only when one of them has the focus of the keyboard, because the user has
/// two fingers there. A screen reader always finds them.
class _ZoomGroup extends StatefulWidget {
  const _ZoomGroup({super.key, required this.always, required this.child});

  final bool always;
  final Widget child;

  @override
  State<_ZoomGroup> createState() => _ZoomGroupState();
}

class _ZoomGroupState extends State<_ZoomGroup> with FocusRingState {
  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: focusChanged,
    child: _Shown(
      isShown: widget.always || showsRing,
      isRtl: Directionality.of(context) == TextDirection.rtl,
      child: widget.child,
    ),
  );
}

class _Shown extends SingleChildRenderObjectWidget {
  const _Shown({required this.isShown, required this.isRtl, required super.child});

  final bool isShown;
  final bool isRtl;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShown(isShown: isShown, isRtl: isRtl);

  @override
  void updateRenderObject(BuildContext context, _RenderShown renderObject) => renderObject
    ..isShown = isShown
    ..isRtl = isRtl;
}

/// A child that does not show takes one pixel. It keeps its place in the sequence of the Tab key, and for a screen reader it
/// keeps its size at the end of the title.
class _RenderShown extends RenderShiftedBox {
  _RenderShown({required this._isShown, required this._isRtl}) : super(null);

  bool _isShown, _isRtl;

  set isShown(bool value) {
    if (value == _isShown) return;
    _isShown = value;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  set isRtl(bool value) {
    if (value == _isRtl) return;
    _isRtl = value;
    markNeedsLayout();
  }

  Size _sizeOf(Size child, BoxConstraints box) => box.constrain(_isShown ? child : Size(1, child.height));

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _sizeOf(child?.getDryLayout(constraints.loosen()) ?? Size.zero, constraints);

  @override
  void performLayout() {
    final child = this.child!..layout(constraints.loosen(), parentUsesSize: true);
    size = _sizeOf(child.size, constraints);
    // The hidden actions are before the next action also in the sequence of the focus.
    (child.parentData! as BoxParentData).offset = Offset(_isRtl ? 0 : size.width - child.size.width, 0);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_isShown) super.paint(context, offset);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      _isShown && super.hitTest(result, position: position);
}

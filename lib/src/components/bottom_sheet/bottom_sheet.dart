import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../app/toast_layer.dart';
import '../../base/motion.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/tokens.g.dart';
import 'sheet_engine.dart';
import 'sheet_header.dart';
import 'sheet_route.dart';
import 'sheet_snap.dart';
import 'sheet_view.dart';
import 'side_space.dart';

export 'sheet_snap.dart' show MonoSheetSnap;
export 'side_space.dart' show MonoSideSheetSpace;

/// Opens a sheet for a short task on top of the screen, for example comments, filters, or the options of a product. It
/// completes with the result of `Navigator.pop`.
///
/// On a phone, and on a tablet in portrait, it is a bottom sheet with a scrim. The user drags it between Half and Full. On a
/// computer, and on a tablet in landscape, the same content is in a side sheet: the page next to it continues to operate.
/// The page leaves the 400 px of the sheet free: each `MonoPageRoute` and each `MonoAppShell` does it. Put a
/// [MonoSideSheetSpace] around the page of a different route, else the sheet covers this part of it.
///
/// ```dart
/// final comment = await showMonoSheet<String>(
///   context: context,
///   title: 'Comments',
///   count: comments.length,
///   builder: (context) => CommentList(comments),
///   footerBuilder: (context) => MonoButton(onPressed: () => Navigator.pop(context, 'new'), child: const Text('Add')),
/// );
/// ```
///
/// - [builder] gives the content. The sheet puts it in a scroll view, and it is never higher than its content. For a long
///   list, set [scrolls] to false and give a `ListView.builder` with no controller: the sheet has the controller. When the
///   content has more than one list, for example one in each tab, the list below the finger scrolls.
/// - The space around the content is 8 px at the top, and 16 px at the other edges. A list of the app gives its own space:
///
///   ```dart
///   scrolls: false,
///   builder: (context) => ListView.builder(
///     padding: EdgeInsetsDirectional.fromSTEB(16, 8, 16, 16 + MediaQuery.paddingOf(context).bottom),
///     itemCount: orders.length,
///     itemBuilder: (context, index) => OrderRow(orders[index]),
///   ),
///   ```
/// - [headerBuilder] gives a part below the title that does not scroll, for example a search field. [footerBuilder] gives an
///   input or one primary button at the bottom edge of the screen, above the keyboard.
/// - [initialSnap] is the snap point at the open. Use [MonoSheetSnap.full] if the user must see all the content.
/// - [onSnapChanged] gets each new snap point, also when the content becomes short: then the sheet has only one, with the name
///   [MonoSheetSnap.half].
/// - The focus goes to [initialFocusNode], else to a control in the sheet with `autofocus`, else to the title. A focus in a
///   text field opens the keyboard.
/// - A drag down, a press on the scrim, the close button, Back, and Escape close the sheet. Put a `PopScope` in the content to
///   keep the sheet open, for example to ask about a change that is not saved.
/// - Use the context of a builder for `Navigator.pop`, not the context of the page.
/// - Next to a side sheet, the page is there for a screen reader too. Tell it that the sheet of the button is open:
///
///   ```dart
///   MergeSemantics(
///     child: Semantics(
///       expanded: isOpen,
///       child: MonoButton(
///         onPressed: () async {
///           setState(() => isOpen = true);
///           await showMonoSheet<void>(context: context, title: 'Comments', builder: buildComments);
///           if (mounted) setState(() => isOpen = false);
///         },
///         child: const Text('Comments'),
///       ),
///     ),
///   )
///   ```
Future<T?> showMonoSheet<T>({
  required BuildContext context,
  required String title,
  int? count,
  required WidgetBuilder builder,
  WidgetBuilder? headerBuilder,
  WidgetBuilder? footerBuilder,
  bool scrolls = true,
  MonoSheetSnap initialSnap = MonoSheetSnap.half,
  ValueChanged<MonoSheetSnap>? onSnapChanged,
  FocusNode? initialFocusNode,
  String? closeLabel,
  String? resizeLabel,
  bool useRootNavigator = true,
  RouteSettings? settings,
}) {
  assert(title.trim().isNotEmpty, 'A sheet needs a title: it is the name of the sheet for a screen reader.');
  assert(initialSnap != MonoSheetSnap.peek, 'Only MonoPersistentSheet has the snap point Peek.');
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  return navigator.push(
    SheetRoute<T>(
      opener: context,
      navigator: navigator,
      source: _source,
      canBeSide: true,
      initialSnap: initialSnap,
      onSnapChanged: onSnapChanged,
      initialFocusNode: initialFocusNode,
      settings: settings,
      viewBuilder: (context, route) {
        final isSide = route.isSide;
        void close() => Navigator.maybePop(context);
        return Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          role: isSide ? null : SemanticsRole.dialog,
          label: title,
          child: SheetView(
            engine: route.engine,
            source: _source,
            isSide: isSide,
            resizeLabel: resizeLabel,
            onHandleDown: close,
            scrolls: scrolls,
            titleNode: route.titleNode,
            header: SheetHeader(
              title: title,
              count: count,
              titleNode: route.titleNode,
              closeLabel: closeLabel,
              onClose: close,
              below: headerBuilder == null ? null : Builder(builder: headerBuilder),
            ),
            content: Builder(builder: builder),
            footer: footerBuilder == null ? null : Builder(builder: footerBuilder),
          ),
        );
      },
    ),
  );
}

const String _source = 'bottom-sheet';

/// A sheet that is always there, on top of a map or of a list of results. It has the snap points Peek, Half, and Full, no
/// scrim, and it never closes.
///
/// On a computer, and on a tablet in landscape, it is a side sheet next to [child].
///
/// ```dart
/// MonoPersistentSheet(
///   title: 'Results',
///   count: shops.length,
///   content: ShopList(shops),
///   child: const ShopMap(),
/// )
/// ```
class MonoPersistentSheet extends StatefulWidget {
  /// Puts a sheet on [child].
  const MonoPersistentSheet({
    super.key,
    required this.title,
    this.count,
    this.header,
    required this.content,
    this.footer,
    this.scrolls = true,
    this.initialSnap = MonoSheetSnap.half,
    this.snap,
    this.onSnapChanged,
    this.resizeLabel,
    required this.child,
  }) : assert(title != '', 'A sheet needs a title: it is the name of the sheet for a screen reader.');

  /// The name of the sheet.
  final String title;

  /// The number of items, after the title.
  final int? count;

  /// A part below the title that does not scroll, for example a search field.
  final Widget? header;

  /// A list or a form. It scrolls only at Full.
  final Widget content;

  /// An input or one primary button at the bottom edge.
  final Widget? footer;

  /// False: [content] has its own scroll view, for example a `ListView.builder` with no controller: the sheet has the
  /// controller. When there is more than one list, the list below the finger scrolls.
  final bool scrolls;

  /// The snap point at the start.
  final MonoSheetSnap initialSnap;

  /// The snap point of a controlled sheet. Null: the sheet keeps its own snap point.
  final MonoSheetSnap? snap;

  /// Gets each new snap point, also when the content becomes short: then the sheet has only one, [MonoSheetSnap.half].
  final ValueChanged<MonoSheetSnap>? onSnapChanged;

  /// The name of the handle.
  final String? resizeLabel;

  /// The screen behind the sheet, for example a map.
  final Widget child;

  @override
  State<MonoPersistentSheet> createState() => _MonoPersistentSheetState();
}

class _MonoPersistentSheetState extends State<MonoPersistentSheet>
    with SingleTickerProviderStateMixin
    implements SheetOwner {
  late final SheetEngine _engine = SheetEngine(
    vsync: this,
    owner: this,
    initialSnap: widget.snap ?? widget.initialSnap,
    enters: false,
  );
  final FocusNode _titleNode = FocusNode(debugLabel: 'sheet title');
  late MonoTokens _mono;
  late bool _reducedMotion;

  @override
  void didUpdateWidget(MonoPersistentSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.snap case final snap? when snap != _engine.snap) _engine.follow(snap);
  }

  @override
  void dispose() {
    _engine.dispose();
    _titleNode.dispose();
    super.dispose();
  }

  @override
  bool get closable => false;

  @override
  bool get reducedMotion => _reducedMotion;

  @override
  MonoTokens get mono => _mono;

  @override
  void emit(MonoMoment moment, {String? variant}) => emitMoment(context, moment, variant: variant, source: _source);

  @override
  void snapChanged(MonoSheetSnap snap) => widget.onSnapChanged?.call(snap);

  @override
  bool askToClose() => false;

  @override
  void closed() {}

  @override
  Widget build(BuildContext context) {
    _mono = context.mono;
    _reducedMotion = reducedMotionOf(context);
    final isSide = hasSideSheet(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        EndSpace(width: isSide ? _mono.size.sheetSideWidth : 0, child: widget.child),
        Semantics(
          container: true,
          explicitChildNodes: true,
          role: SemanticsRole.region,
          label: widget.title,
          child: ToastSpace(
            end: isSide ? _mono.size.sheetSideWidth : 0,
            child: SheetView(
              engine: _engine,
              source: _source,
              isSide: isSide,
              isPersistent: true,
              resizeLabel: widget.resizeLabel,
              scrolls: widget.scrolls,
              titleNode: _titleNode,
              header: SheetHeader(
                title: widget.title,
                count: widget.count,
                titleNode: _titleNode,
                below: widget.header,
              ),
              content: widget.content,
              footer: widget.footer,
            ),
          ),
        ),
      ],
    );
  }
}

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
/// completes with the result of `Navigator.pop`. For a question about an action that the user cannot undo, use
/// `showMonoDialog`. For a short message that confirms a result, use a toast: `MonoToasts.of(context).show(title: 'Saved')`.
///
/// On a phone, and on a tablet in portrait, it is a bottom sheet with a scrim. The user drags it between Half and Full. On a
/// computer, and on a tablet in landscape, the same content is in a side sheet: the page next to it continues to operate.
/// The page leaves the 400 px of the sheet free: each `MonoPageRoute` and each `MonoAppShell` does it. Put a
/// [MonoSideSheetSpace] around the page of a different route, else the sheet covers this part of it.
///
/// There are two forms. When one part of the sheet changes another part, [builder] gives a widget of the app that builds a
/// [MonoSheet]. All the parts then have one state:
///
/// ```dart
/// final quantity = await showMonoSheet<int>(context: context, builder: (context) => const ProductOptions());
/// ```
///
/// For a simple sheet, give the [title] here. [builder] then gives only the content:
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
/// - [title], [count], [scrolls], and [padding] are the values of the [MonoSheet] that this function makes for a simple sheet.
///   [headerBuilder] and [footerBuilder] give its header and its footer. They do not change while the sheet is open.
/// - [initialSnap] is the snap point at the open. Use [MonoSheetSnap.full] if the user must see all the content.
/// - [onSnapChanged] gets each new snap point, also when the content becomes short: then the sheet has only one, with the name
///   [MonoSheetSnap.half].
/// - The focus goes to [initialFocusNode], else to a control in the sheet with `autofocus`, else to the title. A focus in a
///   text field opens the keyboard.
/// - A drag down, a press on the scrim, the close button, Back, and Escape close the sheet. Put a `PopScope` in the content to
///   keep the sheet open, for example to ask about a change that is not saved.
/// - Use the context of a builder for `Navigator.pop`, not the context of the page.
/// - For a form, give a `MonoForm`: the sheet scrolls the fields and the action.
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
  String? title,
  int? count,
  required WidgetBuilder builder,
  WidgetBuilder? headerBuilder,
  WidgetBuilder? footerBuilder,
  bool scrolls = true,
  EdgeInsetsGeometry? padding,
  MonoSheetSnap initialSnap = MonoSheetSnap.half,
  ValueChanged<MonoSheetSnap>? onSnapChanged,
  FocusNode? initialFocusNode,
  String? closeLabel,
  String? resizeLabel,
  bool useRootNavigator = true,
  RouteSettings? settings,
}) {
  assert(title == null || title.trim().isNotEmpty, _needsTitle);
  assert(
    title != null || (count == null && headerBuilder == null && footerBuilder == null && scrolls && padding == null),
    'With no title, the builder gives a MonoSheet. Give the count, the header, the footer, scrolls, and the padding to it.',
  );
  assert(initialSnap != MonoSheetSnap.peek, 'Only MonoPersistentSheet has the snap point Peek.');
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final route = SheetRoute<T>(
    opener: context,
    navigator: navigator,
    source: _source,
    canBeSide: true,
    initialSnap: initialSnap,
    onSnapChanged: onSnapChanged,
    initialFocusNode: initialFocusNode,
    settings: settings,
    viewBuilder: (context, route) => _SheetScope(
      route: route,
      isSide: route.isSide,
      closeLabel: closeLabel,
      resizeLabel: resizeLabel,
      child: title == null
          ? Builder(builder: builder)
          : MonoSheet(
              title: title,
              count: count,
              header: headerBuilder == null ? null : Builder(builder: headerBuilder),
              footer: footerBuilder == null ? null : Builder(builder: footerBuilder),
              scrolls: scrolls,
              padding: padding,
              child: Builder(builder: builder),
            ),
    ),
  );
  assert(() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!route.isActive || route.partsKey.currentContext != null || _hasSheet(route.subtreeContext)) return;
      throw FlutterError(
        'The builder of showMonoSheet built no MonoSheet, thus the sheet has no title and no handle.\n'
        'Build a MonoSheet at all times, also while the data is not there. For a simple sheet, give a title to showMonoSheet.',
      );
    });
    return true;
  }());
  return navigator.push(route);
}

/// True when a [MonoSheet] is below [place], also when its build failed: then the error of the build is sufficient.
bool _hasSheet(BuildContext? place) {
  var has = false;
  void look(Element element) {
    if (has || (has = element.widget is MonoSheet)) return;
    element.visitChildElements(look);
  }

  place?.visitChildElements(look);
  return has;
}

const String _source = 'bottom-sheet';
const String _needsTitle = 'A sheet needs a title: it is the name of the sheet for a screen reader.';

/// All the parts of the sheet of [showMonoSheet]. Build it in a widget of the app: one `setState` of this widget then changes
/// the content, the footer, the title, and the count in the same frame.
///
/// ```dart
/// class ProductOptions extends StatefulWidget {
///   const ProductOptions({super.key});
///
///   @override
///   State<ProductOptions> createState() => _ProductOptionsState();
/// }
///
/// class _ProductOptionsState extends State<ProductOptions> {
///   int _quantity = 1;
///
///   @override
///   Widget build(BuildContext context) => MonoSheet(
///     title: 'Options',
///     footer: MonoButton(
///       onPressed: () => Navigator.pop(context, _quantity),
///       child: Text('Buy for ${12 * _quantity} EUR'),
///     ),
///     child: MonoStepper<int>(
///       label: 'Quantity',
///       min: 1,
///       value: _quantity,
///       onChanged: (value) => setState(() => _quantity = value),
///     ),
///   );
/// }
/// ```
///
/// - The sheet puts [child] in a scroll view, and it is never higher than its content. For a long list, set [scrolls] to false
///   and give a `MonoList.builder`, or a different scroll view with no controller: the sheet has the controller. When there is
///   more than one list, for example one in each tab, the list below the finger scrolls.
///
///   ```dart
///   MonoSheet(
///     title: 'Orders',
///     scrolls: false,
///     child: MonoList.builder(
///       label: 'Orders',
///       itemCount: orders.length,
///       idOf: (index) => orders[index].id,
///       itemBuilder: (context, index) => OrderRow(orders[index]),
///     ),
///   )
///   ```
/// - The space around [child] is 8 px at the top, and 16 px at the other edges. A list has its own space. A `MonoList.builder`
///   keeps out of the safe area at the bottom. A `ListView.builder` needs this space and the safe area in its padding, from a
///   context in the sheet:
///
///   ```dart
///   MonoSheet(
///     title: 'Orders',
///     scrolls: false,
///     child: Builder(
///       builder: (context) => ListView.builder(
///         padding: EdgeInsetsDirectional.fromSTEB(16, 8, 16, 16 + MediaQuery.paddingOf(context).bottom),
///         itemCount: orders.length,
///         itemBuilder: (context, index) => OrderRow(orders[index]),
///       ),
///     ),
///   )
///   ```
/// - For a form, give a `MonoForm`: the sheet scrolls the fields and the action. For a long form, set [scrolls] to false: the
///   form then scrolls by itself, and on a phone its action stays at the bottom edge.
/// - Other widgets can be around the [MonoSheet], for example a `PopScope` that keeps the sheet open and asks about a change that
///   is not saved.
/// - A sheet has one [MonoSheet] at all times, also while the data is not there. The app can give a different widget with a new
///   one, for example after a load: the sheet stays at its place, and the focus stays.
class MonoSheet extends StatelessWidget {
  /// Makes the parts of a sheet.
  const MonoSheet({
    super.key,
    required this.title,
    this.count,
    this.header,
    this.footer,
    this.scrolls = true,
    this.padding,
    required this.child,
  }) : assert(title != '', _needsTitle);

  /// The title. It is the name of the sheet for a screen reader.
  final String title;

  /// The number of items, after the title.
  final int? count;

  /// A part below the title that does not scroll, for example a search field.
  final Widget? header;

  /// An input or one primary button at the bottom edge of the screen, above the keyboard.
  final Widget? footer;

  /// False: [child] has its own scroll view, for example a `MonoList.builder` with no controller.
  final bool scrolls;

  /// The space around [child] when [scrolls] is true. The sheet adds the safe area at the bottom edge. The focus ring of a
  /// control needs 4 px or more.
  final EdgeInsetsGeometry? padding;

  /// The content: a list, a form, or a text.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    assert(title.trim().isNotEmpty, _needsTitle);
    final scope = _SheetScope.of(context);
    final route = scope.route;
    return SheetSemantics(
      route: route,
      label: title,
      child: SheetView(
        key: route.partsKey,
        engine: route.engine,
        source: _source,
        isSide: scope.isSide,
        openerPlace: route.openerPlace,
        resizeLabel: scope.resizeLabel,
        onHandleDown: route.back,
        scrolls: scrolls,
        padding: padding,
        titleNode: route.titleNode,
        header: SheetHeader(
          title: title,
          count: count,
          titleNode: route.titleNode,
          closeLabel: scope.closeLabel,
          onClose: route.back,
          below: header,
        ),
        content: child,
        footer: footer,
      ),
    );
  }
}

/// Gives the route of a sheet to its [MonoSheet].
class _SheetScope extends InheritedWidget {
  const _SheetScope({
    required this.route,
    required this.isSide,
    required this.closeLabel,
    required this.resizeLabel,
    required super.child,
  });

  final SheetRoute<dynamic> route;
  final bool isSide;
  final String? closeLabel;
  final String? resizeLabel;

  /// The sheet around the [MonoSheet] of [context].
  static _SheetScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_SheetScope>();
    assert(
      scope != null,
      'A MonoSheet goes into the builder of showMonoSheet. For a sheet that is always there, use a MonoPersistentSheet.',
    );
    assert(
      () {
        var isFirst = true;
        context.visitAncestorElements((element) {
          isFirst = element.widget is! MonoSheet;
          return isFirst && element.widget is! _SheetScope;
        });
        return isFirst;
      }(),
      'A MonoSheet is in a different MonoSheet. When the builder gives a MonoSheet, do not give a title to showMonoSheet.',
    );
    return scope!;
  }

  @override
  bool updateShouldNotify(_SheetScope oldWidget) =>
      isSide != oldWidget.isSide || closeLabel != oldWidget.closeLabel || resizeLabel != oldWidget.resizeLabel;
}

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
    this.padding,
    this.initialSnap = MonoSheetSnap.half,
    this.snap,
    this.onSnapChanged,
    this.resizeLabel,
    required this.child,
  }) : assert(title != '', _needsTitle);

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

  /// False: [content] has its own scroll view, for example a `MonoList.builder` with no controller: the sheet has the
  /// controller. When there is more than one list, the list below the finger scrolls.
  final bool scrolls;

  /// The space around [content] when [scrolls] is true. The default is 8 px at the top, and 16 px at the other edges. The sheet
  /// adds the safe area at the bottom edge.
  final EdgeInsetsGeometry? padding;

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
              padding: widget.padding,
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

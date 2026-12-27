import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/anchored_surface.dart';
import '../../base/directed_text.dart';
import '../../base/follow_opener.dart';
import '../../base/modal_surface.dart';
import '../../base/motion.dart';
import '../../base/pointer_gate.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../bottom_sheet/sheet_engine.dart';
import '../bottom_sheet/sheet_focus.dart';
import '../bottom_sheet/sheet_route.dart';
import '../bottom_sheet/sheet_view.dart';
import '../button/button.dart';

/// The type of the confirm action of a dialog.
enum MonoDialogVariant {
  /// An action that the user cannot undo, for example "Mark as shipped". The confirm action is a primary button.
  confirm,

  /// An action that removes data, for example "Delete product". The confirm action is a destructive button.
  destructive,
}

/// Asks the user to confirm an action that the user cannot undo. True: the user selected the confirm action.
///
/// On a tablet and on a computer, the dialog is in the center of the window. On a phone, and in a window less than 768 px
/// wide, it is a bottom sheet: there, a drag down and a press on the scrim also close it. Escape and Back close each dialog
/// with no change. When the size of the window changes, an open dialog changes its form and keeps its focus. For detail or for
/// a short task, use `showMonoSheet`. For a short message that confirms a result, use a toast:
/// `MonoToasts.of(context).show(title: 'File deleted')`.
///
/// - [title] names the action and the item: "Delete this product?", and not "Are you sure?".
/// - [description] tells the result: "The file goes to the trash."
/// - [confirmLabel] has the verb of the title: "Delete product", and not "OK" or "Yes".
/// - [cancelLabel] names the safe result: "Keep product", or "Cancel". This action gets the focus.
/// - [confirmEnabled] is false while the action is not possible. Tell the cause in [confirmDisabledReason].
///
/// A press on the confirm action has no effect during the entrance and for a short time after it. Thus a quick double press on
/// the control that opens the dialog does not confirm.
///
/// ```dart
/// final isConfirmed = await showMonoDialog(
///   context: context,
///   variant: MonoDialogVariant.destructive,
///   title: 'Delete this file?',
///   description: 'The file goes to the trash for 30 days.',
///   confirmLabel: 'Delete file',
///   cancelLabel: 'Keep file',
/// );
/// if (isConfirmed) deleteFile();
/// ```
Future<bool> showMonoDialog({
  required BuildContext context,
  required String title,
  required String description,
  required String confirmLabel,
  required String cancelLabel,
  MonoDialogVariant variant = MonoDialogVariant.confirm,
  bool confirmEnabled = true,
  String? confirmDisabledReason,
  bool useRootNavigator = true,
  RouteSettings? settings,
}) async {
  assert(
    confirmEnabled || (confirmDisabledReason ?? '') != '',
    'A disabled action needs its cause. Give confirmDisabledReason, for example "Add a subject first"',
  );
  final dialog = _Dialog(
    opener: context,
    navigator: Navigator.of(context, rootNavigator: useRootNavigator),
    settings: settings,
    title: title,
    text: _Text(title: title, description: description, disabledReason: confirmEnabled ? null : confirmDisabledReason),
    actions: (dialog, {required isPhone}) => _Actions(
      dialog: dialog,
      variant: variant,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      enabled: confirmEnabled,
      disabledReason: confirmDisabledReason,
      isPhone: isPhone,
    ),
  )..open();
  return dialog.result;
}

/// One open dialog. Its route is a bottom sheet or a surface in the center, and it changes with the window.
class _Dialog {
  _Dialog({
    required this.opener,
    required this.navigator,
    required this.settings,
    required this.title,
    required this.text,
    required this.actions,
  });

  final BuildContext opener;
  final NavigatorState navigator;
  final RouteSettings? settings;
  final String title;
  final Widget text;
  final Widget Function(_Dialog dialog, {required bool isPhone}) actions;

  final Completer<bool> _result = Completer();
  late ModalRoute<bool> _route;

  /// The content of the open form. It has the theme and the language of the place that opened the dialog.
  BuildContext? _content;

  /// The place of the control that opened the dialog, in the window. It stays when the page removes the control.
  Rect _place = Rect.zero;

  /// True: the confirm action had the focus last. The safe action has it at the open.
  bool isConfirmFocused = false;

  Future<bool> get result => _result.future;

  /// The place that gives its values to a form. A page can remove the control that opened the dialog, for example at a change of
  /// the window. Then it is the open form.
  BuildContext get _from => opener.mounted ? opener : _content!;

  void open() {
    final origin = FocusOrigin.of(opener);
    _findPlace(origin);
    _show(MonoWindow.of(opener).opensSheets ? _sheet(origin, wasOpen: false) : _center(origin), navigator.push);
  }

  void _show(ModalRoute<bool> route, void Function(ModalRoute<bool> route) add) {
    _route = route;
    add(route);
    unawaited(
      route.popped.then((isConfirmed) {
        // The route of the other form goes away with no result.
        if (route == _route) _result.complete(isConfirmed ?? false);
      }),
    );
  }

  /// Looks at the window in each build of a route.
  void _follow(BuildContext context) {
    _content = context;
    final isPhone = MonoWindow.of(context).opensSheets;
    // Below a different surface, the form changes after the close of that surface.
    if (ModalRoute.isCurrentOf(context) ?? false) {
      if (isPhone != _route is _SheetForm) WidgetsBinding.instance.addPostFrameCallback((_) => _changeForm());
    }
  }

  /// Puts the other form in the place of this one, with no motion and no moment.
  void _changeForm() {
    final old = _route;
    if (!old.isActive || !old.isCurrent) return;
    final isPhone = MonoWindow.of(_from).opensSheets;
    if (isPhone == old is _SheetForm) return;
    final origin = (old as FocusSurface).focusOrigin;
    _findPlace(origin);
    if (isPhone) {
      _show(_sheet(origin, wasOpen: true), (route) {
        navigator.removeRoute(old);
        unawaited(navigator.push(route));
      });
    } else {
      _show(_center(origin), (route) => navigator.replace(oldRoute: old, newRoute: route));
    }
  }

  void _findPlace(FocusOrigin origin) {
    final box = opener.mounted ? opener.findRenderObject() : null;
    final isThere = box is RenderBox && box.attached && box.hasSize;
    _place = origin.place ?? (isThere ? box.localToGlobal(Offset.zero) & box.size : _place);
  }

  _SheetForm _sheet(FocusOrigin origin, {required bool wasOpen}) => _SheetForm(
    opener: _from,
    navigator: navigator,
    settings: settings,
    focusOrigin: origin,
    wasOpen: wasOpen,
    viewBuilder: (context, route) {
      _follow(context);
      final space = context.mono.space;
      return SheetSemantics(
        route: route,
        role: SemanticsRole.alertDialog,
        label: title,
        child: SheetView(
          engine: route.engine,
          source: _source,
          isSingle: true,
          isDialog: true,
          openerPlace: _place,
          // With the handle, 16 px are above the title.
          padding: EdgeInsetsDirectional.fromSTEB(space.x4, space.x1, space.x4, space.x2),
          content: text,
          // With the padding of the sheet, 16 px are above and below the actions.
          footer: Padding(
            padding: EdgeInsetsDirectional.only(bottom: space.x2),
            child: actions(this, isPhone: true),
          ),
        ),
      );
    },
  );

  _CenterForm _center(FocusOrigin origin) {
    final from = _from;
    final mono = from.mono;
    final isReduced = reducedMotionOf(from);
    return _CenterForm(
      opener: from,
      link: OpenerLink.of(from, to: navigator.context),
      settings: settings,
      label: MonoLocalizations.of(from).commonClose,
      focusOrigin: origin,
      motion: ModalMotion(
        enter: isReduced ? mono.timing.reducedIn : mono.duration.base,
        exit: isReduced ? mono.timing.reducedOut : mono.duration.fast,
        enterCurve: mono.easing.easeOut,
        exitCurve: mono.easing.easeIn,
      ),
      surfaceBuilder: (context, animation) {
        _follow(context);
        return _CenteredDialog(
          label: title,
          opener: _place,
          animation: animation,
          text: text,
          actions: actions(this, isPhone: false),
        );
      },
    );
  }
}

const _source = 'dialog';

/// The form of a phone.
class _SheetForm extends SheetRoute<bool> {
  _SheetForm({
    required super.opener,
    required super.navigator,
    required super.viewBuilder,
    required super.focusOrigin,
    required this.wasOpen,
    super.settings,
  }) : super(source: _source);

  /// True: the dialog was open in its other form.
  final bool wasOpen;

  late final SheetEngine _engine = SheetEngine(vsync: navigator!, owner: this, enters: !wasOpen);

  @override
  SheetEngine get engine => _engine;

  @override
  void emit(MonoMoment moment, {String? variant}) {
    if (!wasOpen || moment != MonoMoment.open) super.emit(moment, variant: variant);
  }
}

/// The form of a tablet and of a computer.
class _CenterForm extends ModalSurfaceRoute<bool> implements FocusSurface {
  _CenterForm({
    required super.opener,
    required super.link,
    required super.motion,
    required super.surfaceBuilder,
    required super.label,
    required this.focusOrigin,
    super.settings,
  }) : // The contract names a press on the scrim only for the phone.
       super(source: _source, dismissible: false);

  @override
  final FocusOrigin focusOrigin;

  @override
  Route<Object?>? get pageBeside => null;

  @override
  bool didPop(bool? result) {
    if (!willHandlePopInternally) outsideBuild(focusOrigin.restore);
    return super.didPop(result);
  }
}

/// The dialog in the center of the window.
class _CenteredDialog extends StatefulWidget {
  const _CenteredDialog({
    required this.label,
    required this.opener,
    required this.animation,
    required this.text,
    required this.actions,
  });

  final String label;
  final Rect opener;
  final Animation<double> animation;
  final Widget text;
  final Widget actions;

  @override
  State<_CenteredDialog> createState() => _CenteredDialogState();
}

class _CenteredDialogState extends State<_CenteredDialog> {
  final GlobalKey _text = GlobalKey();

  void _close() => unawaited(Navigator.of(context).maybePop());

  /// The user can hold Escape down after it closed a surface above the dialog. The dialog then stays open.
  static KeyEventResult _onKey(FocusNode node, KeyEvent event) =>
      event is KeyRepeatEvent && event.logicalKey == LogicalKeyboardKey.escape
      ? KeyEventResult.handled
      : KeyEventResult.ignored;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final media = MediaQuery.of(context);
    final bars = media.padding.copyWith(bottom: math.max(media.padding.bottom, media.viewInsets.bottom));
    final corners = BorderRadius.circular(mono.radius.lg);
    Widget surface = DecoratedBox(
      decoration: BoxDecoration(color: mono.color.raised, borderRadius: corners, boxShadow: mono.shadow.overlay),
      child: ClipRRect(
        borderRadius: corners,
        child: Padding(
          padding: EdgeInsets.all(mono.space.x5),
          child: _DialogParts(
            gap: mono.space.x4,
            text: SingleChildScrollView(
              primary: false,
              child: KeyedSubtree(key: _text, child: widget.text),
            ),
            actions: SingleChildScrollView(primary: false, child: widget.actions),
          ),
        ),
      ),
    );
    if (!reducedMotionOf(context)) {
      surface = ScaleTransition(
        scale: Tween<double>(begin: mono.scale.dialogIn, end: 1).animate(widget.animation),
        child: surface,
      );
    }
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      role: SemanticsRole.alertDialog,
      label: widget.label,
      // The gesture of a screen reader that closes a surface.
      onDismiss: _close,
      child: Actions(
        actions: {
          // The route closes with Escape only when the scrim also closes it.
          DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => _close()),
          // The focus is on the actions, and the keys scroll the text.
          ScrollIntent: CallbackAction<ScrollIntent>(
            onInvoke: (intent) => ScrollAction().invoke(intent, _text.currentContext),
          ),
        },
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          onKeyEvent: _onKey,
          child: Padding(
            // On a foldable, the dialog is on the side of the control that opened it.
            padding: besideHinge(bars, media.size, MonoWindow.of(context).hinge, widget.opener),
            child: Center(
              child: FadeTransition(
                opacity: widget.animation,
                child: ConstrainedBox(
                  constraints: BoxConstraints.tightFor(width: DialogGeometry(mono).containerWidth),
                  child: surface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _Part { text, actions }

/// The text above the actions. The actions stay in view, and the text scrolls in the remaining height. In a very low window,
/// the actions get no more than half of the height, and they also scroll.
class _DialogParts extends SlottedMultiChildRenderObjectWidget<_Part, RenderBox> {
  const _DialogParts({required this.gap, required this.text, required this.actions});

  final double gap;
  final Widget text;
  final Widget actions;

  @override
  Iterable<_Part> get slots => _Part.values;

  @override
  Widget childForSlot(_Part slot) => switch (slot) {
    _Part.text => text,
    _Part.actions => actions,
  };

  @override
  _RenderDialogParts createRenderObject(BuildContext context) => _RenderDialogParts(gap);

  @override
  void updateRenderObject(BuildContext context, _RenderDialogParts renderObject) => renderObject.gap = gap;
}

class _RenderDialogParts extends RenderBox with SlottedContainerRenderObjectMixin<_Part, RenderBox> {
  _RenderDialogParts(this._gap);

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  @override
  Iterable<RenderBox> get children => [for (final part in _Part.values) ?childForSlot(part)];

  @override
  void performLayout() {
    final [text, actions] = [...children];
    final width = constraints.maxWidth, height = constraints.maxHeight;
    BoxConstraints below(double height) =>
        BoxConstraints(minWidth: width, maxWidth: width, maxHeight: math.max(0, height));
    actions.layout(below((height - _gap) / 2), parentUsesSize: true);
    text.layout(below(height - _gap - actions.size.height), parentUsesSize: true);
    final top = text.size.height + _gap;
    (actions.parentData! as BoxParentData).offset = Offset(0, top);
    size = constraints.constrain(Size(width, top + actions.size.height));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(child, offset + (child.parentData! as BoxParentData).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => children.any(
    (child) => result.addWithPaintOffset(
      offset: (child.parentData! as BoxParentData).offset,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    ),
  );
}

/// The title, the text, and the cause of a disabled action.
class _Text extends StatelessWidget {
  const _Text({required this.title, required this.description, required this.disabledReason});

  final String title;
  final String description;
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final style = textStyleOf(context, MonoTextSize.small, color: mono.color.fg2);
    Widget node(Widget text, {bool header = false}) =>
        Semantics(container: true, header: header, headingLevel: header ? 2 : null, child: text);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DialogGeometry(mono).titleGap,
      children: [
        node(
          header: true,
          DirectedText(
            title,
            style: textStyleOf(
              context,
              MonoTextSize.title3,
              weight: mono.fontWeight.strong,
              color: mono.color.fgStrong,
            ),
            textScaler: titleScalerOf(context),
          ),
        ),
        node(DirectedText(description, style: style)),
        if (disabledReason case final reason?) node(DirectedText(reason, style: style)),
      ],
    );
  }
}

/// The safe action and the confirm action.
class _Actions extends StatelessWidget {
  const _Actions({
    required this.dialog,
    required this.variant,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.enabled,
    required this.disabledReason,
    required this.isPhone,
  });

  final _Dialog dialog;
  final MonoDialogVariant variant;
  final String confirmLabel;
  final String cancelLabel;
  final bool enabled;
  final String? disabledReason;
  final bool isPhone;

  @override
  Widget build(BuildContext context) {
    final geometry = DialogGeometry(context.mono);
    void close({required bool isConfirmed}) {
      // A second press during the exit does not close the page below.
      if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop(isConfirmed);
    }

    final size = isPhone ? MonoButtonSize.lg : MonoButtonSize.md;
    Widget watch(Widget action, {required bool isConfirm}) => Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (hasFocus) {
        if (hasFocus) dialog.isConfirmFocused = isConfirm;
      },
      child: action,
    );
    final safeButton = MonoButton(
      variant: MonoButtonVariant.ghost,
      size: size,
      block: isPhone,
      autofocus: !dialog.isConfirmFocused,
      onPressed: () => close(isConfirmed: false),
      child: Text(cancelLabel, textAlign: TextAlign.center),
    );
    final confirmButton = MonoButton(
      variant: switch (variant) {
        MonoDialogVariant.confirm => MonoButtonVariant.primary,
        MonoDialogVariant.destructive => MonoButtonVariant.destructive,
      },
      size: size,
      block: isPhone,
      autofocus: dialog.isConfirmFocused,
      disabledReason: enabled ? null : disabledReason,
      onPressed: enabled ? () => close(isConfirmed: true) : null,
      child: Text(confirmLabel, textAlign: TextAlign.center),
    );
    final safe = watch(safeButton, isConfirm: false);
    final confirm = watch(_LateGate(child: confirmButton), isConfirm: true);
    if (isPhone) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: geometry.phoneFooterGap,
        children: [confirm, safe],
      );
    }
    // Two long labels go on two lines.
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: geometry.footerGap,
      runSpacing: geometry.footerGap,
      children: [safe, confirm],
    );
  }
}

/// Lets a pointer to [child] only after the entrance of the surface and the time of a double press. A key and a screen reader
/// do not wait.
class _LateGate extends StatefulWidget {
  const _LateGate({required this.child});

  final Widget child;

  @override
  State<_LateGate> createState() => _LateGateState();
}

class _LateGateState extends State<_LateGate> with SingleTickerProviderStateMixin {
  // Not a timer: a test that waits for the end of all motion then also waits for the gate.
  late final AnimationController _wait = AnimationController(
    vsync: this,
    duration: kDoubleTapTimeout,
    animationBehavior: AnimationBehavior.preserve,
  );
  Animation<double>? _entrance;

  void _look([AnimationStatus? _]) {
    if ((_entrance?.isCompleted ?? true) && _wait.isDismissed) unawaited(_wait.forward());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final entrance = ModalRoute.of(context)?.animation;
    if (entrance == _entrance) return;
    _entrance?.removeStatusListener(_look);
    _entrance = entrance?..addStatusListener(_look);
    _look();
  }

  @override
  void dispose() {
    _entrance?.removeStatusListener(_look);
    _wait.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _wait,
    builder: (context, child) => PointerGate(isOpen: _wait.isCompleted, child: child),
    child: widget.child,
  );
}

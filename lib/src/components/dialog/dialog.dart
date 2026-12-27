import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/anchored_surface.dart';
import '../../base/directed_text.dart';
import '../../base/modal_surface.dart';
import '../../base/motion.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../bottom_sheet/sheet_focus.dart';
import '../bottom_sheet/sheet_route.dart';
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
/// with no change. For detail or for a short task, use `showMonoSheet`.
///
/// - [title] names the action and the item: "Delete this product?", and not "Are you sure?".
/// - [description] tells the result: "The file goes to the trash."
/// - [confirmLabel] has the verb of the title: "Delete product", and not "OK" or "Yes".
/// - [cancelLabel] names the safe result: "Keep product", or "Cancel". This action gets the focus.
/// - [confirmEnabled] is false while the action is not possible. Tell the cause in [confirmDisabledReason].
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
}) async {
  final text = _Text(
    title: title,
    description: description,
    disabledReason: confirmEnabled ? null : confirmDisabledReason,
  );
  _Actions actions({required bool isPhone}) => _Actions(
    variant: variant,
    confirmLabel: confirmLabel,
    cancelLabel: cancelLabel,
    enabled: confirmEnabled,
    disabledReason: confirmDisabledReason,
    isPhone: isPhone,
  );
  if (MonoWindow.of(context).opensSheets) {
    final isConfirmed = await showContentSheet<bool>(
      context: context,
      source: 'dialog',
      label: title,
      builder: (context) {
        final space = context.mono.space;
        return SheetParts(
          // With the handle, 16 px are above the title.
          padding: EdgeInsetsDirectional.fromSTEB(space.x4, space.x1, space.x4, space.x2),
          content: text,
          // With the padding of the sheet, 16 px are above and below the actions.
          footer: Padding(
            padding: EdgeInsetsDirectional.only(bottom: space.x2),
            child: actions(isPhone: true),
          ),
        );
      },
    );
    return isConfirmed ?? false;
  }
  final mono = context.mono;
  final box = context.findRenderObject();
  final opener = box is RenderBox && box.attached && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : Rect.zero;
  final before = FocusManager.instance.primaryFocus;
  final origin = FocusOrigin.of(context);
  final isConfirmed = await showModalSurface<bool>(
    context: context,
    source: 'dialog',
    // The contract names a press on the scrim only for the phone.
    dismissible: false,
    motion: ModalMotion(
      enter: mono.duration.base,
      exit: mono.duration.fast,
      enterCurve: mono.easing.easeOut,
      exitCurve: mono.easing.easeIn,
    ),
    builder: (context, animation) => _CenteredDialog(
      label: title,
      opener: opener,
      animation: animation,
      text: text,
      actions: actions(isPhone: false),
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) => _giveBack(origin, before));
  return isConfirmed ?? false;
}

/// The focus goes back to the control that opened the dialog, but not when the app moved it to a different control.
void _giveBack(FocusOrigin origin, FocusNode? before) {
  final now = FocusManager.instance.primaryFocus;
  if (now == null || now is FocusScopeNode || now == before || now.context == null) origin.restore();
}

/// The dialog in the center of the window.
class _CenteredDialog extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final mono = context.mono;
    final media = MediaQuery.of(context);
    final bars = media.padding.copyWith(bottom: math.max(media.padding.bottom, media.viewInsets.bottom));
    final corners = BorderRadius.circular(mono.radius.lg);
    Widget surface = DecoratedBox(
      decoration: BoxDecoration(color: mono.color.raised, borderRadius: corners, boxShadow: mono.shadow.overlay),
      child: ClipRRect(
        borderRadius: corners,
        child: SingleChildScrollView(
          primary: false,
          padding: EdgeInsets.all(mono.space.x5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: mono.space.x4,
            children: [text, actions],
          ),
        ),
      ),
    );
    if (!reducedMotionOf(context)) {
      surface = ScaleTransition(
        scale: Tween<double>(begin: mono.scale.dialogIn, end: 1).animate(animation),
        child: surface,
      );
    }
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      role: SemanticsRole.alertDialog,
      label: label,
      child: Actions(
        // The route closes with Escape only when the scrim also closes it.
        actions: {
          DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => unawaited(Navigator.of(context).maybePop())),
        },
        child: Padding(
          // On a foldable, the dialog is on the side of the control that opened it.
          padding: besideHinge(bars, media.size, MonoWindow.of(context).hinge, opener),
          child: Center(
            child: FadeTransition(
              opacity: animation,
              child: ConstrainedBox(
                constraints: BoxConstraints.tightFor(width: DialogGeometry(mono).containerWidth),
                child: surface,
              ),
            ),
          ),
        ),
      ),
    );
  }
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
    Widget node(Widget text, {bool header = false}) => Semantics(container: true, header: header, child: text);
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
    required this.variant,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.enabled,
    required this.disabledReason,
    required this.isPhone,
  });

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
    final safe = MonoButton(
      variant: MonoButtonVariant.ghost,
      size: size,
      block: isPhone,
      autofocus: true,
      onPressed: () => close(isConfirmed: false),
      child: Text(cancelLabel, textAlign: TextAlign.center),
    );
    final confirm = MonoButton(
      variant: switch (variant) {
        MonoDialogVariant.confirm => MonoButtonVariant.primary,
        MonoDialogVariant.destructive => MonoButtonVariant.destructive,
      },
      size: size,
      block: isPhone,
      disabledReason: enabled ? null : disabledReason,
      onPressed: enabled ? () => close(isConfirmed: true) : null,
      child: Text(confirmLabel, textAlign: TextAlign.center),
    );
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

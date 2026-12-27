import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/announcer.dart';
import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/focus_after.dart';
import '../../base/kept_focus.dart';
import '../../base/motion.dart';
import '../../base/spoken.dart';
import '../../base/tells_when_shown.dart';
import '../../base/text_style.dart';
import '../../base/tinted_area.dart';
import '../../base/tone.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icon_data.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../icon_button/icon_button.dart';

export 'alert_stack.dart';

/// The one action of an alert: a small button that solves the problem.
@immutable
final class MonoAlertAction {
  /// Makes an action with [label], which tells the step for the user, for example "Try again".
  const MonoAlertAction({required this.label, required this.onPressed, this.disabledReason});

  /// The label.
  final String label;

  /// The action. Null disables the button. Then the text of the alert tells the cause.
  final VoidCallback? onPressed;

  /// The cause of the disabled state for a screen reader.
  final String? disabledReason;
}

/// A message in the flow of the page, which stays until the problem stops.
///
/// ```dart
/// MonoAlert(
///   tone: MonoTone.danger,
///   title: 'The payment did not complete',
///   text: 'Use a different card, or try again.',
///   action: MonoAlertAction(label: 'Try again', onPressed: pay),
/// )
/// ```
///
/// Use [MonoAlert.new] in a section or in a form, and [MonoAlert.banner] below the app bar for the page or the account. For
/// two banners or more, use a `MonoAlertStack`. For the result of an action, use a toast.
///
/// The title starts with the result, for example "Message not sent". It is never only the word Error.
class MonoAlert extends StatefulWidget {
  /// Makes an alert for one section or one field. It has no close button.
  const MonoAlert({
    super.key,
    this.tone = MonoTone.info,
    required this.title,
    required this.text,
    this.action,
    this.actionBelow,
  }) : _isBanner = false,
       icon = null,
       secondLine = null,
       blocking = false,
       onDismiss = null,
       dismissLabel = null,
       assert(tone != MonoTone.neutral && tone != MonoTone.highlight, 'An inline alert has one of the four signals');

  /// Makes an alert for the page or the account. With [onDismiss], the user can close it.
  const MonoAlert.banner({
    super.key,
    this.tone = MonoTone.info,
    this.icon,
    required this.title,
    required this.text,
    this.secondLine,
    this.action,
    this.actionBelow,
    this.blocking = false,
    this.onDismiss,
    this.dismissLabel,
  }) : _isBanner = true,
       assert(tone != MonoTone.highlight, 'A banner has a signal, or it is neutral'),
       assert((tone == MonoTone.neutral) == (icon != null), 'Only a neutral banner has an icon of its own');

  /// The type of the message. Use danger only when the user must do an action.
  final MonoTone tone;

  /// The icon of a neutral banner, for example `MonoIcon(MonoIcons.offline)`.
  final Widget? icon;

  /// The result of the message, for example "Payment failed".
  final String title;

  /// The details of the message and the step for the user.
  final String text;

  /// A second line of text in a banner.
  final String? secondLine;

  /// One action or no action.
  final MonoAlertAction? action;

  /// The place of the action. Null puts the action of a banner below the text on a phone and in a window less than 768 px
  /// wide. In each other place it is next to the text while there is space.
  final bool? actionBelow;

  /// True for a banner about a problem that stops the user. It has no close button.
  final bool blocking;

  /// Called after the user closed the banner and it went away. The banner shows again when it gets a new [title] or [text].
  final VoidCallback? onDismiss;

  /// The name of the close button. The default is "Close".
  final String? dismissLabel;

  final bool _isBanner;

  bool get _hasClose => onDismiss != null && !blocking;

  bool _hasWordsOf(MonoAlert other) => title == other.title && text == other.text;

  @override
  State<MonoAlert> createState() => _MonoAlertState();
}

enum _Entrance { expand, fade, none }

class _MonoAlertState extends State<MonoAlert>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin, TellsWhenShown {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );

  /// The alert on the screen. While it closes, it keeps its message, also when the app gives a new one.
  late MonoAlert _shown = widget;

  /// The alert that the user closed.
  MonoAlert? _closed;

  /// In a list that scrolls far away and back, the alert does not come in, vibrate, and speak a second time, and a closed one
  /// does not come back.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _motion.addStatusListener(_onMotion);
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) whenShown(_enter);
  }

  @override
  void didUpdateWidget(MonoAlert oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_motion.status == AnimationStatus.reverse) return;
    if (_closed case final closed?) {
      whenShown(() {
        if (!widget._hasWordsOf(closed)) _enter();
      });
      return;
    }
    final isNew = !widget._hasWordsOf(_shown) || widget.tone != _shown.tone;
    if (_started && isNew) whenShown(() => _tell(widget));
    _shown = widget;
  }

  _Entrance get _entrance => _shown._isBanner || _shown.tone == MonoTone.warning
      ? _Entrance.expand
      : _shown.tone == MonoTone.danger
      ? _Entrance.fade
      : _Entrance.none;

  bool get _fades => _entrance == _Entrance.fade || reducedMotionOf(context);

  void _enter() {
    _started = true;
    _closed = null;
    _shown = widget;
    final mono = context.mono;
    _motion
      ..duration = _fades ? mono.duration.fast : mono.duration.base
      ..value = _entrance == _Entrance.none ? 1 : 0
      ..forward();
    final entered = widget;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final moment = switch (entered.tone) {
        MonoTone.success => MonoMoment.success,
        MonoTone.warning => MonoMoment.warning,
        MonoTone.danger => MonoMoment.error,
        _ => null,
      };
      if (moment != null) emitMoment(context, moment, source: 'alert');
      _tell(entered);
    });
  }

  void _tell(MonoAlert alert) => announce(
    context,
    joinSpoken(context, [alert.title, alert.text, alert.secondLine])!,
    assertive: alert.tone == MonoTone.danger,
  );

  void _close() {
    if (_motion.status == AnimationStatus.reverse) return;
    final mono = context.mono;
    // The first press closes the banner. A second one, or a key that repeats, does nothing.
    setState(() {
      _motion
        ..reverseDuration = _fades ? mono.timing.reducedOut : mono.duration.base
        ..reverse();
    });
  }

  void _onMotion(AnimationStatus status) {
    if (status != AnimationStatus.dismissed) return;
    final closed = _shown;
    setState(() => _closed = closed);
    closed.onDismiss?.call();
    // A message that came while the banner closed.
    if (mounted && !widget._hasWordsOf(closed)) setState(_enter);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_closed != null) return const SizedBox.shrink();
    // The same widgets for the two motions. Thus an action keeps its focus when the tone or the setting for the motion changes.
    return FadeTransition(
      opacity: _fades ? _motion : kAlwaysCompleteAnimation,
      child: SizeTransition(
        sizeFactor: _fades ? kAlwaysCompleteAnimation : _motion.drive(CurveTween(curve: context.mono.easing.easeInOut)),
        alignment: Alignment.topCenter,
        // A screen reader reads the text and the buttons of this alert, and then the next alert.
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: FocusAfter(
            child: FocusHome(child: _Box(_shown, onClose: _shown._hasClose ? _close : null)),
          ),
        ),
      ),
    );
  }
}

/// The fill, the icon, the texts, and the buttons.
class _Box extends StatelessWidget {
  const _Box(this.alert, {required this.onClose});

  final MonoAlert alert;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = AlertGeometry(mono);
    final isBanner = alert._isBanner;
    final (fill, sign) = switch (alert.tone) {
      MonoTone.success => (color.successSoft, color.successText),
      MonoTone.warning => (color.warningSoft, color.warningText),
      MonoTone.danger => (color.dangerSoft, color.dangerText),
      MonoTone.neutral => (color.selected, color.fg2),
      _ => (color.accentSoft, color.accentText),
    };
    final hasClose = onClose != null;
    // The target of a small button is higher than its look. The space below it becomes smaller, thus the look has the
    // correct place, and the texts get this space again.
    final inset = math.max<double>(0, (mono.size.targetMin - mono.size.controlSm) / 2);
    final (block, start, end) = isBanner
        ? (geometry.bannerPaddingBlock, geometry.bannerPaddingStart, geometry.bannerPaddingEnd)
        : (geometry.inlinePaddingBlock, geometry.inlinePaddingInline, geometry.inlinePaddingInline);
    final title = textStyleOf(context, MonoTextSize.body, color: color.fgStrong, weight: mono.fontWeight.strong);
    final line = lineHeightOf(context, title);
    // The close button shows only its icon, and the icon is at the center of the first line of the title. Its target also uses
    // the padding above the title. The box of an action next to the text keeps the full padding, and the close button is then
    // in line with the action.
    final action = alert.action;
    final actionBelow = alert.actionBelow ?? (isBanner && MonoWindow.of(context).opensSheets);
    final firstLine = block + line / 2;
    final actionLine = math.max(firstLine, block + mono.size.controlSm / 2);
    final closeLine = action == null || actionBelow ? firstLine : actionLine;
    final closeHeight = math.max(mono.size.targetMin, mono.size.controlSm);
    final closeSpace = hasClose ? geometry.iconGap - geometry.actionsGap : 0.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(isBanner ? geometry.bannerRadius : mono.radius.lg),
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(start, 0, hasClose ? end - inset : end, block - inset),
        // The close button is above an action below the text. Its place in the focus order and for a screen reader is the last
        // one in each layout.
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsetsDirectional.only(top: block, end: geometry.iconGap),
                child: SizedBox(
                  height: math.max(line, mono.size.icon),
                  child: Center(
                    child: ExcludeSemantics(
                      child: DefaultTextStyle.merge(
                        style: TextStyle(color: sign),
                        child: IconSize(size: mono.size.icon, child: alert.icon ?? MonoIcon(_iconOf(alert.tone))),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: block - inset),
                  child: FitRow(
                    gap: geometry.iconGap - closeSpace,
                    runGap: math.max(0, geometry.iconGap - 2 * inset),
                    minTextWidth: MediaQuery.textScalerOf(context).scale(geometry.textMinWidth / 7) * 7 + closeSpace,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    endCenter: inset + line / 2,
                    endBelow: actionBelow,
                    text: Padding(
                      padding: EdgeInsetsDirectional.only(top: inset, bottom: inset, end: closeSpace),
                      child: _texts(context, geometry, title),
                    ),
                    end: action == null
                        ? null
                        // When only the action goes away, the alert gets the focus.
                        : _Place(
                            1,
                            child: FocusAfter(
                              accepts: (_) => false,
                              child: MonoButton(
                                size: MonoButtonSize.sm,
                                variant: isBanner ? MonoButtonVariant.secondary : MonoButtonVariant.outline,
                                onPressed: action.onPressed,
                                disabledReason: action.disabledReason,
                                child: Text(action.label),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
              if (onClose case final onClose?)
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: math.max(0, geometry.actionsGap - inset),
                    top: math.max(0, closeLine - closeHeight / 2),
                  ),
                  child: _Place(
                    2,
                    child: _Close(
                      label: alert.dismissLabel ?? MonoLocalizations.of(context).alertDismiss,
                      onPressed: onClose,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _texts(BuildContext context, AlertGeometry geometry, TextStyle title) {
    final mono = context.mono;
    final second = alert.secondLine;
    final small = textStyleOf(context, MonoTextSize.small, color: mono.color.fg2);
    return Semantics(
      container: true,
      sortKey: const OrdinalSortKey(0, name: _Place.name),
      role: alert.tone == MonoTone.danger ? SemanticsRole.alert : SemanticsRole.status,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: geometry.titleGap,
        children: [
          DirectedText(alert.title, style: title),
          DirectedText(
            alert.text,
            style: alert._isBanner ? textStyleOf(context, MonoTextSize.body, color: mono.color.fg) : small,
          ),
          if (second != null) DirectedText(second, style: small),
        ],
      ),
    );
  }

  static MonoIconData _iconOf(MonoTone tone) => switch (tone) {
    MonoTone.success => MonoIcons.success,
    MonoTone.warning => MonoIcons.warning,
    MonoTone.danger => MonoIcons.error,
    _ => MonoIcons.info,
  };
}

/// One button of an alert, with its place in the focus order and for a screen reader.
class _Place extends StatelessWidget {
  const _Place(this.place, {required this.child});

  static const String name = 'alert';

  final double place;
  final Widget child;

  @override
  Widget build(BuildContext context) => FocusTraversalOrder(
    order: NumericFocusOrder(place),
    child: Semantics(
      container: true,
      sortKey: OrdinalSortKey(place, name: name),
      child: child,
    ),
  );
}

/// The close button of a banner.
class _Close extends StatefulWidget {
  const _Close({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  State<_Close> createState() => _CloseState();
}

class _CloseState extends State<_Close> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final color = context.mono.color;
    return MouseRegion(
      opaque: false,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: TintedArea(
        child: MonoIconButton(
          size: MonoButtonSize.sm,
          label: widget.label,
          icon: MonoIcon(MonoIcons.close, color: _isHovered ? color.fgStrong : color.fg2),
          onPressed: widget.onPressed,
        ),
      ),
    );
  }
}

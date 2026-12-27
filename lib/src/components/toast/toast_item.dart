import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/open_surfaces.dart';
import '../../base/announcer.dart';
import '../../base/cross_fade.dart';
import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/motion.dart';
import '../../base/spinner.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../icon_button/icon_button.dart';
import 'toast_queue.dart';
import 'toast_reader.dart';

/// One toast: the surface, the disc with the icon, the title, the text, and the buttons.
class ToastItem extends StatefulWidget {
  /// Shows [content].
  const ToastItem({
    super.key,
    required this.entry,
    required this.content,
    required this.repeats,
    required this.leaves,
    required this.queue,
    required this.onHover,
    required this.onFinger,
  });

  /// The toast.
  final ToastEntry entry;

  /// What the toast shows.
  final ToastContent content;

  /// How many times the app showed the same toast again.
  final int repeats;

  /// True: the toast goes out.
  final bool leaves;

  /// The queue of the toast.
  final ToastQueue queue;

  /// The pointer goes in or out.
  final ValueChanged<bool> onHover;

  /// A finger goes down on the toast, or it goes up.
  final ValueChanged<PointerEvent> onFinger;

  @override
  State<ToastItem> createState() => _ToastItemState();
}

class _ToastItemState extends State<ToastItem> with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve)
    ..addStatusListener(_onStatus);
  CurvedAnimation? _fade;
  late final ToastTag _tag = ToastTag(widget.entry);
  double _enterDistance = 0;

  /// The place when the toast goes out before the end of its entrance.
  double? _rest;
  MonoToastTone? _toldTone;
  String? _message;
  bool _isTold = false;

  /// It runs while the screen reader reads the message: an estimate, because no platform tells the end.
  Timer? _speech;

  @override
  void initState() {
    super.initState();
    widget.entry.isBuilt = true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mono = context.mono;
    final reduced = reducedMotionOf(context);
    _in
      ..duration = reduced ? mono.timing.reducedIn : mono.duration.base
      ..reverseDuration = reduced ? mono.timing.reducedOut : mono.duration.fast;
    _enterDistance = reduced ? 0 : ToastGeometry(mono).enterDistance;
    if (_fade != null) return;
    _fade = CurvedAnimation(parent: _in, curve: mono.easing.easeOut, reverseCurve: mono.easing.easeIn.flipped);
    _in.forward();
    _tell();
  }

  @override
  void didUpdateWidget(ToastItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.leaves && !oldWidget.leaves) {
      _rest = _drop;
      _in.reverse();
    } else if (widget.content != oldWidget.content) {
      _tell();
    } else if (widget.repeats != oldWidget.repeats) {
      _tell(isRepeat: true);
    }
  }

  @override
  void dispose() {
    _speech?.cancel();
    _fade?.dispose();
    _in.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && widget.leaves) widget.queue.remove(widget.entry);
  }

  double get _drop => _rest ?? _enterDistance * (1 - _fade!.value);

  /// The moment and the message come with the first frame of the entrance, and of the change to a result. When the app shows the
  /// same toast again, only the message comes again, but not before the end of the first one.
  void _tell({bool isRepeat = false}) {
    final content = widget.content;
    if (!isRepeat) _isTold = OpenSurfaces.any;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.entry.phase != ToastPhase.shows) return;
      final before = _toldTone;
      _toldTone = content.tone;
      final moment = switch (content.tone) {
        MonoToastTone.info => MonoMoment.notify,
        MonoToastTone.success => MonoMoment.success,
        MonoToastTone.warning => MonoMoment.warning,
        MonoToastTone.danger => MonoMoment.error,
        MonoToastTone.loading => null,
      };
      if (moment != null && (before == null || before == MonoToastTone.loading)) {
        emitMoment(context, moment, source: 'toast');
      }
      final action = content.action;
      final message = [
        content.title,
        ?content.text,
        if (action?.onPressed != null) MonoLocalizations.of(context).toastActionAvailable(action!.label),
      ].where((text) => text.isNotEmpty).map(_sentence).join(' ');
      if (message == _message && (!isRepeat || _speech!.isActive)) return;
      _message = message;
      _speech?.cancel();
      // ignore-rule: the time of a screen reader, not a motion
      _speech = Timer(Duration(seconds: 1 + message.length ~/ _lettersPerSecond), () {});
      announce(context, message, assertive: content.tone == MonoToastTone.danger);
    });
  }

  /// The usual speed of a screen reader.
  static const int _lettersPerSecond = 15;

  static final RegExp _end = RegExp('[.!?\u2026\u3002\uff01\uff1f\u061f\u06d4]\$');

  /// The screen reader stops between the title, the text, and the action.
  static String _sentence(String text) => _end.hasMatch(text) ? text : '$text.';

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.escape || event is! KeyDownEvent) return KeyEventResult.ignored;
    widget.queue.dismiss(widget.entry);
    return KeyEventResult.handled;
  }

  void _act() {
    if (widget.entry.phase != ToastPhase.shows) return;
    // The toast closes first: the action can show the same toast again, or it can move the focus.
    widget.queue.close(widget.entry, byUser: true);
    widget.content.action?.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ToastGeometry(mono);
    final content = widget.content;
    final action = content.action;
    final corners = BorderRadius.circular(mono.radius.lg);
    final text = MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: geometry.textGap,
        children: [
          DirectedText(
            content.title,
            style: textStyleOf(context, MonoTextSize.small, weight: mono.fontWeight.strong, color: mono.color.fgStrong),
          ),
          if (content.text case final text? when text.isNotEmpty)
            DirectedText(text, style: textStyleOf(context, MonoTextSize.caption, color: mono.color.fg2)),
        ],
      ),
    );
    final buttons = [
      if (action != null)
        Flexible(
          child: MonoButton(
            variant: MonoButtonVariant.outline,
            size: MonoButtonSize.sm,
            disabledReason: action.onPressed == null ? action.disabledReason ?? content.text : null,
            onPressed: action.onPressed == null ? null : _act,
            child: Text(action.label),
          ),
        ),
      if (content.stays)
        MonoIconButton(
          label: MonoLocalizations.of(context).toastDismiss,
          size: MonoButtonSize.sm,
          icon: const MonoIcon(MonoIcons.close),
          onPressed: () => widget.queue.dismiss(widget.entry),
        ),
    ];
    final surface = DecoratedBox(
      decoration: BoxDecoration(color: mono.color.raised, borderRadius: corners, boxShadow: mono.shadow.overlay),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          geometry.containerPaddingStart,
          geometry.containerPaddingBlock,
          geometry.containerPaddingEnd,
          geometry.containerPaddingBlock,
        ),
        child: Row(
          spacing: geometry.containerGap,
          children: [
            CrossFade(
              id: content.tone,
              child: _Disc(tone: content.tone),
            ),
            Expanded(
              child: FitRow(
                text: text,
                gap: geometry.containerGap,
                runGap: geometry.containerGap,
                endAlignment: AlignmentDirectional.centerEnd,
                end: buttons.isEmpty
                    ? null
                    : Row(mainAxisSize: MainAxisSize.min, spacing: geometry.containerGap, children: buttons),
              ),
            ),
          ],
        ),
      ),
    );
    return AnimatedBuilder(
      animation: _in,
      builder: (context, child) => Transform.translate(offset: Offset(0, _drop), child: child),
      child: FadeTransition(
        opacity: _fade!,
        child: IgnorePointer(
          ignoring: widget.leaves,
          child: ExcludeFocus(
            excluding: widget.leaves,
            child: ExcludeSemantics(
              excluding: widget.leaves,
              child: MouseRegion(
                onEnter: (_) => widget.onHover(true),
                onExit: (_) => widget.onHover(false),
                child: Listener(
                  onPointerDown: widget.onFinger,
                  onPointerUp: widget.onFinger,
                  onPointerCancel: widget.onFinger,
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onKeyEvent: _onKey,
                    child: Semantics(
                      tagForChildren: _tag,
                      child: Semantics(
                        container: true,
                        explicitChildNodes: true,
                        // The announcer tells each message. On the web, an alert also tells it when no surface is open.
                        role: content.tone == MonoToastTone.danger && !_isTold
                            ? SemanticsRole.alert
                            : SemanticsRole.status,
                        child: surface,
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
}

/// The sign of the tone.
class _Disc extends StatelessWidget {
  const _Disc({required this.tone});

  final MonoToastTone tone;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ToastGeometry(mono);
    final color = mono.color;
    final (fill, front, icon) = switch (tone) {
      MonoToastTone.info => (color.accentSoft, color.accentText, MonoIcons.info),
      MonoToastTone.success => (color.successSoft, color.successText, MonoIcons.success),
      MonoToastTone.warning => (color.warningSoft, color.warningText, MonoIcons.warning),
      MonoToastTone.danger => (color.dangerSoft, color.dangerText, MonoIcons.error),
      MonoToastTone.loading => (color.selected, color.fg2, null),
    };
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
        child: SizedBox.square(
          dimension: geometry.discSize,
          child: Center(
            child: icon == null
                ? Spinner(size: geometry.iconSize, color: front, delayed: false)
                : MonoIcon(icon, size: geometry.iconSize, color: front),
          ),
        ),
      ),
    );
  }
}

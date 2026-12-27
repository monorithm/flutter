import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/drag.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'notification.dart';

/// One notification. A press opens it, and a swipe to the start side marks it as read.
class NotificationRow extends StatelessWidget {
  /// Shows [item] with the text [time].
  const NotificationRow({
    super.key,
    required this.item,
    required this.time,
    required this.focusNode,
    required this.onOpen,
    required this.onMarkRead,
  });

  /// The notification.
  final MonoNotification item;

  /// The time for the reader.
  final String time;

  /// The focus of the row.
  final FocusNode focusNode;

  /// Opens the notification.
  final VoidCallback onOpen;

  /// Marks the notification as read. Null: there is no swipe.
  final VoidCallback? onMarkRead;

  @override
  Widget build(BuildContext context) {
    final words = MonoLocalizations.of(context);
    final mark = item.unread ? onMarkRead : null;
    return MergeSemantics(
      child: Semantics(
        customSemanticsActions: mark == null
            ? null
            : {CustomSemanticsAction(label: words.notificationListMarkRead): mark},
        child: _Swipe(
          onEnd: mark,
          child: Pressable(
            source: 'notification-list',
            target: false,
            focusNode: focusNode,
            onPressed: onOpen,
            label: _nameOf([if (item.unread) words.notificationListUnread, item.title, item.text, time], words),
            builder: (context, state) => _Look(item: item, time: time, state: state),
          ),
        ),
      ),
    );
  }
}

/// A text that ends with a mark that makes a pause. A quotation mark can come after it.
final RegExp _pause = RegExp(
  '[.,;:!?\u2026\u060c\u061b\u061f\u06d4\u0964\u3001\u3002\uff01\uff0c\uff1f][\\p{Pe}\\p{Pf}\\p{Pi}"\']*\$',
  unicode: true,
);

/// The texts in their sequence, with a pause after each one.
String _nameOf(List<String?> texts, MonoLocalizations words) => texts.nonNulls
    .map((text) => text.trim())
    .where((text) => text.isNotEmpty)
    .reduce((first, second) => _pause.hasMatch(first) ? '$first $second' : words.commonJoin(first, second));

class _Look extends StatelessWidget {
  const _Look({required this.item, required this.time, required this.state});

  final MonoNotification item;
  final String time;
  final PressState state;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = NotificationListGeometry(mono);
    final isOver = state.pressed || state.hovered;
    final (circle, glyph) = switch (item.tone) {
      // On the fill of the row, the circle has a different fill, thus it stays visible.
      MonoNotificationTone.neutral => (state.hovered && !state.pressed ? color.pressed : color.selected, color.fg2),
      MonoNotificationTone.warning => (color.warningSoft, color.warningText),
      MonoNotificationTone.danger => (color.dangerSoft, color.dangerText),
    };
    return FocusRing(
      show: state.ring,
      form: FocusRingForm.inside,
      child: ColoredBox(
        color: state.pressed
            ? color.pressed
            : state.hovered
            ? color.selected
            : color.selected.withValues(alpha: 0),
        child: NotificationFrame(
          icon: DecoratedBox(
            decoration: BoxDecoration(color: circle, shape: BoxShape.circle),
            child: Center(
              child: DefaultTextStyle.merge(
                style: TextStyle(color: glyph),
                child: IconSize(size: geometry.iconGlyph, child: item.icon ?? const MonoIcon(MonoIcons.bell)),
              ),
            ),
          ),
          texts: [
            DirectedText(
              item.title,
              style: textStyleOf(
                context,
                MonoTextSize.body,
                color: item.unread ? color.fgStrong : color.fg,
                weight: item.unread ? mono.fontWeight.strong : mono.fontWeight.regular,
              ),
            ),
            if (item.text case final text? when text.isNotEmpty)
              DirectedText(text, style: textStyleOf(context, MonoTextSize.small, color: color.fg2)),
            DirectedText(
              time,
              // The muted color has too little contrast on the fills of the row.
              style: textStyleOf(
                context,
                MonoTextSize.caption,
                color: isOver ? color.fg2 : color.fgMuted,
                tabular: true,
              ),
            ),
          ],
          dot: item.unread
              ? DecoratedBox(
                  decoration: BoxDecoration(color: color.accent, shape: BoxShape.circle),
                )
              : null,
        ),
      ),
    );
  }
}

/// The places of the parts of a notification. Its shape while the list loads has the same places.
class NotificationFrame extends StatelessWidget {
  /// Puts the parts at their places.
  const NotificationFrame({super.key, required this.icon, required this.texts, this.dot});

  /// The circle.
  final Widget icon;

  /// The lines.
  final List<Widget> texts;

  /// The sign of an unread notification. A read one keeps the space.
  final Widget? dot;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = NotificationListGeometry(mono);
    // The geometry has the place of the dot for a line with the usual height. In a higher line, the dot goes down with the
    // center of the line.
    final line = lineHeightOf(context, textStyleOf(context, MonoTextSize.body));
    final dotTop = geometry.dotTop + (line - mono.metrics(MonoTextSize.body).lineHeight) / 2;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: geometry.itemPaddingInline, vertical: geometry.itemPaddingBlock),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: geometry.itemGap,
        children: [
          SizedBox.square(dimension: geometry.iconSize, child: icon),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: geometry.textsGap, children: texts),
          ),
          Padding(
            padding: EdgeInsets.only(top: math.max(0, dotTop)),
            child: SizedBox.square(dimension: geometry.dotSize, child: dot),
          ),
        ],
      ),
    );
  }
}

/// A swipe to the start side. The row follows the finger, and it always goes back.
class _Swipe extends StatefulWidget {
  const _Swipe({required this.onEnd, required this.child});

  /// The action of a swipe that is long enough. Null: no swipe.
  final VoidCallback? onEnd;
  final Widget child;

  @override
  State<_Swipe> createState() => _SwipeState();
}

class _SwipeState extends State<_Swipe> with SingleTickerProviderStateMixin {
  late final AnimationController _way = AnimationController.unbounded(
    vsync: this,
    value: 0,
    animationBehavior: AnimationBehavior.preserve,
  );
  double _finger = 0;

  /// The distance from which the swipe marks the notification: two circles of the icon.
  double get _limit => NotificationListGeometry(context.mono).iconSize * 2;

  @override
  void didUpdateWidget(_Swipe oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The notification becomes read on a different device while the finger moves it.
    if (widget.onEnd == null && _way.value > 0 && !_way.isAnimating) _back();
  }

  @override
  void dispose() {
    _way.dispose();
    super.dispose();
  }

  void _move(DragUpdateDetails details) {
    final isLtr = Directionality.of(context) == TextDirection.ltr;
    _finger += isLtr ? -details.delta.dx : details.delta.dx;
    final over = _finger - _limit;
    // After the limit, the row follows more slowly.
    _way.value = _finger <= 0 ? 0 : (over > 0 ? _limit + over / 4 : _finger);
  }

  void _release(DragEndDetails details, {required bool isCancelled}) {
    if (!isCancelled && _finger >= _limit) widget.onEnd?.call();
    _back();
  }

  void _back() {
    if (reducedMotionOf(context)) {
      _way.value = 0;
    } else {
      springTo(_way, 0, context.mono.spring.control, precision: 0.5);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return RawGestureDetector(
      excludeFromSemantics: true,
      gestures: {
        if (widget.onEnd != null)
          SidewaysDragRecognizer: GestureRecognizerFactoryWithHandlers<SidewaysDragRecognizer>(
            SidewaysDragRecognizer.new,
            (drag) => drag
              ..supportedDevices = const {PointerDeviceKind.touch, PointerDeviceKind.stylus}
              ..onStart = ((_) => _finger = 0)
              ..onUpdate = _move
              ..onEnd = ((details) => _release(details, isCancelled: drag.isCancelled)),
          ),
      },
      child: AnimatedBuilder(
        animation: _way,
        builder: (context, child) {
          final way = _way.value < 0 ? 0.0 : _way.value;
          final isLtr = Directionality.of(context) == TextDirection.ltr;
          return Stack(
            children: [
              if (way > 0)
                PositionedDirectional(
                  end: 0,
                  top: 0,
                  bottom: 0,
                  width: way,
                  child: ClipRect(
                    child: ColoredBox(
                      color: mono.color.accentSoft,
                      child: OverflowBox(
                        minWidth: 0,
                        maxWidth: double.infinity,
                        minHeight: 0,
                        child: MonoIcon(
                          MonoIcons.check,
                          color: _finger >= _limit ? mono.color.accentText : mono.color.fg2,
                        ),
                      ),
                    ),
                  ),
                ),
              Transform.translate(key: const ValueKey('row'), offset: Offset(isLtr ? -way : way, 0), child: child),
            ],
          );
        },
        child: widget.child,
      ),
    );
  }
}

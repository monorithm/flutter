import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'drag.dart';
import 'last_input.dart';

/// What a [Scrubber] shows.
@immutable
final class ScrubberState {
  /// Makes the state of one frame.
  const ScrubberState({required this.place, required this.ring, required this.isActive});

  /// The current time as a part of the length, from 0 to 1.
  final double place;

  /// True while the focus ring shows.
  final bool ring;

  /// True while the pointer is on the timeline, during a drag, and with the focus ring.
  final bool isActive;
}

/// The timeline of a sound or of a video as a control: a press or a drag on it moves to a time.
///
/// It starts at the left in each language, and the right arrow key is always forward. The arrow keys and a screen reader move
/// by [step], Home goes to the start, and End goes to the end. A drag only shows the time: the move comes at the release. A
/// scroll of the page that starts here changes nothing.
class Scrubber extends StatefulWidget {
  /// Makes a timeline with the look of [builder].
  const Scrubber({
    super.key,
    this.item,
    required this.label,
    required this.position,
    required this.duration,
    required this.textOf,
    required this.onSeek,
    required this.onScrub,
    required this.focusNode,
    this.height,
    required this.builder,
  });

  /// The time of one step.
  static const Duration step = Duration(seconds: 5); // ignore-rule: a value of the contract

  /// The item. A new item ends the drag.
  final Object? item;

  /// The name for a screen reader.
  final String label;

  /// The current time, or the time below the pointer during a drag.
  final Duration position;

  /// The length. Null: it is not known, and the timeline is not a control.
  final Duration? duration;

  /// The words of a time for a screen reader, for example "0:14 of 0:42".
  final String Function(Duration position) textOf;

  /// Called at a move to a time.
  final ValueChanged<Duration> onSeek;

  /// Called during a drag with the time below the pointer, and with null at its end.
  final ValueChanged<Duration?> onScrub;

  /// The focus of the timeline.
  final FocusNode focusNode;

  /// The height of the target. The default is `size.targetMin`.
  final double? height;

  /// Builds the look.
  final Widget Function(BuildContext context, ScrubberState state) builder;

  @override
  State<Scrubber> createState() => _ScrubberState();
}

class _ScrubberState extends State<Scrubber> with FocusRingState<Scrubber> {
  OneFingerDrag? _finger;
  Offset _downAt = Offset.zero;
  Duration? _dragged;
  bool _isHovered = false;

  // The time after a key, before the next build. Two keys can come in one frame.
  Duration? _latest;

  bool get _isControl => widget.duration != null;

  @override
  void didUpdateWidget(Scrubber oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.item, widget.item)) _dragged = null;
  }

  Duration _timeAt(Offset place) {
    final width = context.size!.width;
    return width > 0 ? (widget.duration ?? Duration.zero) * (place.dx / width).clamp(0, 1) : Duration.zero;
  }

  void _seek(Duration to) {
    final length = widget.duration!;
    final time = to.isNegative
        ? Duration.zero
        : to > length
        ? length
        : to;
    _latest = time;
    widget.onSeek(time);
  }

  void _follow(Offset place) {
    if (!_isControl) return;
    setState(() => _dragged = _timeAt(place));
    widget.onScrub(_dragged);
  }

  /// After a press with a mouse, the keys operate at this time. A finger does not move the focus, thus the on-screen keyboard of
  /// a text field stays open.
  void _takeFocus(PointerDeviceKind? kind) {
    if ((kind ?? PointerDeviceKind.touch) != PointerDeviceKind.touch) widget.focusNode.requestFocus();
  }

  void _onDragEnd(DragEndDetails details) {
    final to = _dragged;
    if (to == null) return;
    setState(() => _dragged = null);
    if (_isControl && !(_finger?.isCancelled ?? false)) _seek(to);
    widget.onScrub(null);
  }

  Map<Type, GestureRecognizerFactory> get _gestures => {
    LaterFingersRecognizer: GestureRecognizerFactoryWithHandlers<LaterFingersRecognizer>(
      () => LaterFingersRecognizer(() => _finger?.isBusy ?? false),
      (_) {},
    ),
    SidewaysDragRecognizer: GestureRecognizerFactoryWithHandlers<SidewaysDragRecognizer>(
      () => SidewaysDragRecognizer(debugOwner: this),
      (drag) {
        _finger = drag;
        drag
          ..onDown = ((details) => _downAt = details.localPosition)
          ..onStart = (details) {
            _takeFocus(details.kind);
            _follow(details.localPosition);
          }
          ..onUpdate = (details) {
            if (_dragged != null) _follow(details.localPosition);
          }
          ..onEnd = _onDragEnd;
      },
    ),
    TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
      () => TapGestureRecognizer(debugOwner: this),
      (tap) => tap.onTapUp = (details) {
        if (!_isControl) return;
        _takeFocus(details.kind);
        _seek(_timeAt(_downAt));
      },
    ),
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isMetaPressed) return KeyEventResult.ignored;
    final now = _latest ?? widget.position;
    final to = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowDown => now - Scrubber.step,
      LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowUp => now + Scrubber.step,
      LogicalKeyboardKey.home => Duration.zero,
      LogicalKeyboardKey.end => widget.duration,
      _ => null,
    };
    if (to == null) return KeyEventResult.ignored;
    if (event is! KeyUpEvent && _isControl) _seek(to);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    _latest = null;
    final Scrubber(:position, :duration, :textOf, :focusNode) = widget;
    final length = duration ?? Duration.zero;
    String? textAfter(Duration step) {
      final to = position + step;
      return duration == null
          ? null
          : textOf(
              to.isNegative
                  ? Duration.zero
                  : to > length
                  ? length
                  : to,
            );
    }

    void Function()? move(Duration step) => duration == null ? null : () => _seek((_latest ?? widget.position) + step);
    final state = ScrubberState(
      place: length > Duration.zero ? (position.inMicroseconds / length.inMicroseconds).clamp(0, 1) : 0,
      ring: showsRing,
      isActive: _isControl && (_isHovered || _dragged != null || showsRing),
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Semantics(
        container: true,
        slider: true,
        enabled: _isControl,
        label: widget.label,
        value: duration == null ? null : textOf(position),
        increasedValue: textAfter(Scrubber.step),
        decreasedValue: textAfter(-Scrubber.step),
        onIncrease: move(Scrubber.step),
        onDecrease: move(-Scrubber.step),
        child: Semantics(
          focusable: _isControl,
          focused: isFocused,
          // The same rule as the Focus widget of Flutter: iOS sends this action also for the focus of VoiceOver.
          onFocus: !_isControl || defaultTargetPlatform == TargetPlatform.iOS ? null : focusNode.requestFocus,
          child: Focus(
            focusNode: focusNode,
            // The length can go away, for example with a new item. The focus then stays.
            canRequestFocus: _isControl || focusNode.hasFocus,
            includeSemantics: false,
            onFocusChange: focusChanged,
            onKeyEvent: _onKey,
            child: MouseRegion(
              cursor: _isControl ? SystemMouseCursors.click : MouseCursor.defer,
              onEnter: (_) => setState(() => _isHovered = true),
              onExit: (_) => setState(() => _isHovered = false),
              child: RawGestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                gestures: _isControl || _dragged != null ? _gestures : const {},
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: widget.height ?? context.mono.size.targetMin),
                  child: Center(heightFactor: 1, child: widget.builder(context, state)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

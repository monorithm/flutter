import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/press_scale.dart';
import '../../base/pressable.dart';
import '../../base/spinner.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../button/button.dart';
import '../icon_button/icon_button.dart';
import 'recorder_session.dart';

/// The microphone in its two forms. A finger or a pen holds the round form. A mouse, a key, and a screen reader press it.
class RecorderMicrophone extends StatefulWidget {
  /// Makes the microphone.
  const RecorderMicrophone({
    super.key,
    required this.isRound,
    required this.phase,
    required this.isHeld,
    required this.focusNode,
    required this.onHold,
    required this.onSlide,
    required this.onRelease,
    required this.onInterrupt,
    required this.onPress,
  });

  /// True: the round form for a finger.
  final bool isRound;

  /// The step of the recording.
  final RecorderPhase phase;

  /// A finger holds the microphone.
  final bool isHeld;

  /// The focus of the control.
  final FocusNode focusNode;

  /// A finger comes on the microphone at rest, or during the wait that a press started.
  final VoidCallback onHold;

  /// The finger moved by this distance from its start: to the right it is more than 0.
  final ValueChanged<double> onSlide;

  /// The finger leaves the microphone.
  final VoidCallback onRelease;

  /// The system took the finger away.
  final VoidCallback onInterrupt;

  /// A press with no hold.
  final VoidCallback onPress;

  @override
  State<RecorderMicrophone> createState() => _RecorderMicrophoneState();
}

class _RecorderMicrophoneState extends State<RecorderMicrophone> {
  static const Set<PointerDeviceKind> _fingers = {
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.unknown,
  };

  int? _pointer;
  double _from = 0;

  /// The spinner shows after its delay. The icon then goes away.
  bool _spins = false;

  @override
  void didUpdateWidget(RecorderMicrophone oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.phase != RecorderPhase.asking) _spins = false;
  }

  void _onDown(PointerDownEvent event) {
    if (_pointer != null || !_fingers.contains(event.kind) || widget.phase == RecorderPhase.recording) return;
    _pointer = event.pointer;
    _from = event.position.dx;
    widget.onHold();
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer == _pointer) widget.onSlide(event.position.dx - _from);
  }

  void _onEnd(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    event is PointerCancelEvent ? widget.onInterrupt() : widget.onRelease();
  }

  void _onSpinner() {
    setState(() => _spins = true);
    announce(context, MonoLocalizations.of(context).audioRecorderWaiting);
  }

  Widget _spinner(Color color) => widget.phase == RecorderPhase.asking
      ? IgnorePointer(
          child: Center(
            child: Spinner(color: color, onShown: _onSpinner),
          ),
        )
      : const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final words = MonoLocalizations.of(context);
    const icon = MonoIcon(MonoIcons.mic);
    if (!widget.isRound) {
      return Stack(
        children: [
          MonoIconButton(
            label: words.audioRecorderRecord,
            icon: _spins ? const SizedBox.shrink() : icon,
            size: MonoButtonSize.sm,
            focusNode: widget.focusNode,
            onPressed: widget.onPress,
          ),
          Positioned.fill(child: _spinner(color.fg)),
        ],
      );
    }
    final geometry = AudioRecorderGeometry(mono);
    final isOn = widget.phase == RecorderPhase.recording;
    final size = geometry.microphoneSize;
    return Pressable(
      source: 'audio-recorder',
      label: words.audioRecorderRecord,
      tip: words.audioRecorderRecord,
      focusNode: widget.focusNode,
      onPressed: widget.onPress,
      builder: (context, state) => Listener(
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onEnd,
        onPointerCancel: _onEnd,
        child: RawGestureDetector(
          gestures: {
            // The page does not scroll below the finger, and the press of the button does not start a second recording.
            EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              () => EagerGestureRecognizer(supportedDevices: _fingers),
              (_) {},
            ),
          },
          child: FocusRing(
            show: state.ring,
            radius: size / 2,
            child: PressScale(
              // The scale is only for the press: the finger stays on the microphone during a recording.
              pressed: !isOn && (state.pressed || widget.isHeld),
              scale: mono.scale.pressIcon,
              child: SmoothBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isOn
                      ? color.danger
                      : state.hovered
                      ? color.primaryHover
                      : color.primary,
                  boxShadow: [
                    BoxShadow(
                      color: isOn ? color.dangerSoft : color.dangerSoft.withValues(alpha: 0),
                      spreadRadius: geometry.microphoneRing,
                    ),
                  ],
                ),
                child: SizedBox.square(
                  dimension: size,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (!_spins)
                        Center(
                          child: IconSize(
                            size: geometry.microphoneIcon,
                            child: DefaultTextStyle.merge(
                              style: TextStyle(color: isOn ? color.mediaFg : color.primaryFg),
                              child: icon,
                            ),
                          ),
                        ),
                      _spinner(color.primaryFg),
                    ],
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

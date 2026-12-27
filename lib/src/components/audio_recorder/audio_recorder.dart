import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import 'recorder_device.dart';
import 'recorder_microphone.dart';
import 'recorder_session.dart';

export 'recorder_device.dart'
    show MonoAudioRecorderDevice, MonoAudioRecorderException, MonoAudioRecorderProblem, MonoAudioRecorderRecording;

/// The two forms of the microphone.
enum MonoAudioRecorderForm {
  /// Phones and tablets: the finger holds the microphone, a release sends, and a slide to the start side cancels.
  hold,

  /// A mouse, a trackpad, and a keyboard: one press starts, and two controls end the recording.
  toggle,
}

/// A recorder for a short sound item, for example a voice note. It gives the recording to the app.
///
/// The app gives the microphone in a [MonoAudioRecorderDevice]. The recorder takes the width of its place, and the microphone
/// is at the end side. To put a message field in the row, give it to [field]: it goes away during a recording and keeps its
/// text. Keep the microphone away from the edge of the screen, because a gesture of the system can start there.
///
/// ```dart
/// MonoAudioRecorder<String>(
///   device: microphone,
///   maxDuration: const Duration(minutes: 2),
///   onSend: (recording) => sendFile(recording.content, recording.duration),
/// )
/// ```
class MonoAudioRecorder<T extends Object> extends StatefulWidget {
  /// Makes a recorder with the microphone [device].
  const MonoAudioRecorder({
    super.key,
    required this.device,
    required this.onSend,
    this.form,
    this.label,
    this.field,
    this.maxDuration,
    this.onStart,
    this.onCancel,
    this.onError,
    this.onOpenSettings,
  });

  /// The microphone of the app.
  final MonoAudioRecorderDevice<T> device;

  /// Called with the recording when the user sends it.
  final ValueChanged<MonoAudioRecorderRecording<T>> onSend;

  /// The form. Null: hold for the density of a finger, and toggle for the density of a pointer.
  final MonoAudioRecorderForm? form;

  /// The name for a screen reader. The default is "Audio recorder" in the language of the user.
  final String? label;

  /// A control that shares the row with the microphone, for example a message field.
  final Widget? field;

  /// The maximum length. The recording then stops, and the user sends it or cancels it.
  final Duration? maxDuration;

  /// Called when the microphone starts to record. [onSend], [onCancel], or [onError] comes after it.
  final VoidCallback? onStart;

  /// Called when a recording ends and nothing goes out.
  final VoidCallback? onCancel;

  /// Called when a recording cannot start or fails. The row shows the problem and the next step.
  final ValueChanged<MonoAudioRecorderProblem>? onError;

  /// Opens the settings of the device. When the user blocked the microphone, the row then has a control for it.
  final VoidCallback? onOpenSettings;

  @override
  State<MonoAudioRecorder<T>> createState() => _MonoAudioRecorderState<T>();
}

class _MonoAudioRecorderState<T extends Object> extends State<MonoAudioRecorder<T>> implements RecorderListener<T> {
  late final RecorderSession<T> _session = RecorderSession(
    listener: this,
    times: () => (shortest: context.mono.duration.recordMin, hint: context.mono.duration.toast),
  );
  late final AppLifecycleListener _app;
  final GlobalKey _microphone = GlobalKey(debugLabel: 'microphone');
  final FocusNode _microphoneNode = FocusNode(debugLabel: 'microphone');
  final FocusNode _send = FocusNode(debugLabel: 'stop and send');
  final FocusNode _cancel = FocusNode(debugLabel: 'cancel recording');
  final FocusNode _field = FocusNode(debugLabel: 'recorder field', canRequestFocus: false, skipTraversal: true);

  /// The distance of the finger from its start.
  final ValueNotifier<double> _slide = ValueNotifier(0);
  bool _isHeld = false;

  /// A release cancels.
  bool _isArmed = false;

  /// The focus was in the field, and the field goes away.
  bool _wasTyping = false;
  bool _hadControls = false;
  String? _told;

  @override
  void initState() {
    super.initState();
    _session
      ..device = widget.device
      ..maxDuration = widget.maxDuration
      ..addListener(_onSession);
    // A recording of an app that is not visible stops, and it is not lost.
    _app = AppLifecycleListener(onHide: _halt);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A different page covers the recorder.
    if (!TickerMode.valuesOf(context).enabled) scheduleMicrotask(_halt);
  }

  @override
  void didUpdateWidget(MonoAudioRecorder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _session.maxDuration = widget.maxDuration;
    if (!identical(oldWidget.device, widget.device)) {
      final isStarted = _session.phase == RecorderPhase.recording;
      _session.device = widget.device;
      _endHold();
      _follow();
      if (isStarted) scheduleMicrotask(() => widget.onCancel?.call());
    }
  }

  @override
  void dispose() {
    _app.dispose();
    _session.dispose();
    _slide.dispose();
    for (final node in [_microphoneNode, _send, _cancel, _field]) {
      node.dispose();
    }
    super.dispose();
  }

  void _halt() {
    if (!mounted || _session.phase != RecorderPhase.recording) return;
    _session
      ..halt()
      ..interrupt();
    _endHold();
  }

  bool get _hasControls => _session.phase == RecorderPhase.recording && _session.grip == RecorderGrip.controls;

  void _onSession() {
    _follow();
    setState(() {});
  }

  /// The focus, the slide, and the texts for a screen reader follow the session.
  void _follow() {
    final isRecording = _session.phase == RecorderPhase.recording;
    final hadControls = _hadControls;
    final hasControls = _hadControls = _hasControls;
    final focused = FocusManager.instance.primaryFocus;
    // The app can remove the field before the microphone records. The focus is then on no control.
    final isTyping = _field.hasFocus || _wasTyping && (focused == null || focused is FocusScopeNode);
    _wasTyping = _session.phase == RecorderPhase.asking && isTyping;
    if (hasControls && !hadControls) {
      _moveFocus(_send);
    } else if (hadControls && !hasControls && (_send.hasFocus || _cancel.hasFocus) ||
        isRecording && !hasControls && isTyping) {
      _moveFocus(_microphoneNode);
    }
    isRecording ? _arm(_slide.value) : _isArmed = false;
    final words = MonoLocalizations.of(context);
    final text = _messageOf(words) ?? (_session.isStopped ? words.audioRecorderStopped : null);
    if (text != null && text != _told) announce(context, text);
    _told = text;
  }

  /// The control is there after the next frame.
  void _moveFocus(FocusNode node) => SchedulerBinding.instance.addPostFrameCallback((_) {
    if (mounted && node.context != null) node.requestFocus();
  });

  // The session.

  @override
  void onStart() => widget.onStart?.call();

  @override
  void onSend(MonoAudioRecorderRecording<T> recording) {
    emitMoment(context, MonoMoment.send, source: 'audio-recorder');
    widget.onSend(recording);
  }

  @override
  void onCancel() => widget.onCancel?.call();

  @override
  void onProblem(MonoAudioRecorderProblem problem) {
    _endHold();
    emitMoment(context, MonoMoment.error, source: 'audio-recorder');
    widget.onError?.call(problem);
  }

  // The finger.

  void _onHold() {
    emitMoment(context, MonoMoment.press, source: 'audio-recorder');
    setState(() => _isHeld = true);
    unawaited(_session.start(RecorderGrip.hold));
  }

  void _onSlide(double move) {
    if (!_isHeld) return;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    // Only a slide to the start side has an effect.
    _slide.value = isRtl ? math.max(0, move) : math.min(0, move);
    _arm(_slide.value);
  }

  void _arm(double slide) {
    final isArmed =
        _isHeld &&
        _session.phase == RecorderPhase.recording &&
        slide.abs() >= AudioRecorderGeometry(context.mono).slideCancelDistance;
    if (isArmed == _isArmed) return;
    setState(() => _isArmed = isArmed);
    emitMoment(context, MonoMoment.threshold, source: 'audio-recorder', variant: isArmed ? 'on' : 'off');
  }

  void _endHold() {
    if (!_isHeld) return;
    _slide.value = 0;
    setState(() => _isHeld = _isArmed = false);
  }

  void _onRelease() {
    // The recording stopped before, for example because a different app came to the front. The two controls end it.
    if (!_isHeld) return;
    final cancels = _isArmed;
    _endHold();
    _session.release(cancels: cancels);
  }

  void _onInterrupt() {
    if (!_isHeld) return;
    _endHold();
    _session.interrupt();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.escape || event is KeyUpEvent) return KeyEventResult.ignored;
    if (_session.phase == RecorderPhase.idle) return KeyEventResult.ignored;
    final text = FocusManager.instance.primaryFocus?.context?.findAncestorStateOfType<EditableTextState>();
    // This Escape closes the candidates of an input method in the field.
    if (text != null && text.textEditingValue.composing.isValid) return KeyEventResult.ignored;
    if (event is KeyDownEvent) _session.cancel();
    return KeyEventResult.handled;
  }

  // The look.

  String? _messageOf(MonoLocalizations words) => switch (_session.message) {
    null => null,
    RecorderHint(again: true) => words.audioRecorderHoldAgain,
    RecorderHint() => words.audioRecorderHint,
    RecorderFailure(problem: MonoAudioRecorderProblem.denied) => words.audioRecorderDenied,
    RecorderFailure(problem: MonoAudioRecorderProblem.noMicrophone) => words.audioRecorderNoMicrophone,
    RecorderFailure(problem: MonoAudioRecorderProblem.notSupported) => words.audioRecorderNotSupported,
    RecorderFailure(problem: MonoAudioRecorderProblem.failed) => words.audioRecorderFailed,
  };

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = AudioRecorderGeometry(mono);
    final words = MonoLocalizations.of(context);
    final form =
        widget.form ?? (mono.density == MonoDensity.touch ? MonoAudioRecorderForm.hold : MonoAudioRecorderForm.toggle);
    // During a hold, the form stays: the finger is on the microphone.
    final isRound = _isHeld || form == MonoAudioRecorderForm.hold;
    final isRecording = _session.phase == RecorderPhase.recording;
    final hasControls = _hasControls;
    final field = widget.field;
    final text = _messageOf(words);
    final isFailed = _session.message is RecorderFailure;
    final messageFill = isFailed ? color.dangerSoft : color.raised;
    final message = text == null ? null : _message(context, words, text, isFailed: isFailed);
    final gap = isRound ? geometry.containerHoldGap : geometry.containerToggleGap;
    final content = isRecording
        ? _recording(context, words, gap)
        : field == null
        ? message
        : null;
    final row = DecoratedBox(
      decoration: BoxDecoration(
        color: isRecording
            ? color.raised
            : message != null && field == null
            ? messageFill
            : null,
        borderRadius: BorderRadius.circular(isRound ? geometry.containerHoldRadius : mono.radius.lg),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: isRound ? geometry.microphoneSize + 2 * geometry.containerPadding : 0),
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: geometry.containerPaddingStart,
            top: geometry.containerPadding,
            end: geometry.containerPadding,
            bottom: geometry.containerPadding,
          ),
          child: Row(
            spacing: hasControls ? 0 : gap,
            children: [
              Expanded(
                child: field == null
                    ? content ?? const SizedBox.shrink()
                    : Stack(
                        alignment: AlignmentDirectional.centerStart,
                        children: [
                          // The field keeps its content and the height of the row.
                          Focus(
                            focusNode: _field,
                            canRequestFocus: false,
                            skipTraversal: true,
                            includeSemantics: false,
                            child: Visibility(
                              visible: !isRecording,
                              maintainState: true,
                              maintainAnimation: true,
                              maintainSize: true,
                              child: ExcludeFocus(excluding: isRecording, child: field),
                            ),
                          ),
                          ?content,
                        ],
                      ),
              ),
              if (!hasControls)
                RecorderMicrophone(
                  key: _microphone,
                  isRound: isRound,
                  phase: _session.phase,
                  isHeld: _isHeld,
                  focusNode: _microphoneNode,
                  onHold: _onHold,
                  onSlide: _onSlide,
                  onRelease: _onRelease,
                  onInterrupt: _onInterrupt,
                  onPress: () => unawaited(_session.start(RecorderGrip.controls)),
                ),
            ],
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label ?? words.audioRecorderLabel,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: field == null
            ? row
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (message != null)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: messageFill,
                        borderRadius: BorderRadius.circular(mono.radius.md),
                      ),
                      child: Padding(padding: EdgeInsets.all(mono.space.x2), child: message),
                    ),
                  row,
                ],
              ),
      ),
    );
  }

  Widget _message(BuildContext context, MonoLocalizations words, String text, {required bool isFailed}) {
    final mono = context.mono;
    final openSettings = widget.onOpenSettings;
    final isDenied = switch (_session.message) {
      RecorderFailure(problem: MonoAudioRecorderProblem.denied) => true,
      _ => false,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: mono.space.x2,
      children: [
        DirectedText(
          text,
          style: textStyleOf(context, MonoTextSize.small, color: isFailed ? mono.color.dangerText : mono.color.fgMuted),
        ),
        if (isDenied && openSettings != null)
          MonoButton(size: MonoButtonSize.sm, onPressed: openSettings, child: Text(words.audioRecorderOpenSettings)),
      ],
    );
  }

  /// The dot, the time, and the text or the controls.
  Widget _recording(BuildContext context, MonoLocalizations words, double gap) {
    final mono = context.mono;
    final geometry = AudioRecorderGeometry(mono);
    final isStopped = _session.isStopped;
    final muted = textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted);
    final stopped = isStopped ? DirectedText(words.audioRecorderStopped, style: muted) : null;
    final time = <Widget>[
      Semantics(
        container: !isStopped,
        image: !isStopped,
        label: isStopped ? null : words.audioRecorderRecording,
        child: DecoratedBox(
          decoration: BoxDecoration(shape: BoxShape.circle, color: isStopped ? mono.color.fgFaint : mono.color.danger),
          child: SizedBox.square(dimension: geometry.dotSize),
        ),
      ),
      _RecorderTime(session: _session, isStopped: isStopped),
    ];
    if (!_hasControls) {
      return Row(
        spacing: gap,
        children: [
          ...time,
          Expanded(
            child: ClipRect(
              child: Center(
                heightFactor: 1,
                child: _isArmed
                    ? DirectedText(
                        words.audioRecorderRelease,
                        align: TextAlign.center,
                        style: textStyleOf(context, MonoTextSize.small, color: mono.color.dangerText),
                      )
                    : stopped ?? _slideText(context, words, muted),
              ),
            ),
          ),
        ],
      );
    }
    return FitRow(
      gap: gap,
      runGap: geometry.containerPadding,
      textWraps: false,
      endAlignment: AlignmentDirectional.centerEnd,
      text: Row(
        spacing: gap,
        children: [
          ...time,
          if (stopped != null) Flexible(child: stopped),
        ],
      ),
      end: Wrap(
        alignment: WrapAlignment.end,
        spacing: geometry.containerToggleGap,
        runSpacing: geometry.containerPadding,
        children: [
          MonoButton(
            variant: MonoButtonVariant.ghost,
            size: MonoButtonSize.sm,
            focusNode: _cancel,
            onPressed: _session.cancel,
            child: Text(words.audioRecorderCancel),
          ),
          MonoButton(
            variant: MonoButtonVariant.primary,
            size: MonoButtonSize.sm,
            focusNode: _send,
            onPressed: () => unawaited(_session.send()),
            child: Text(words.audioRecorderSend),
          ),
        ],
      ),
    );
  }

  /// The text follows the finger 1 : 1, also with reduced motion.
  Widget _slideText(BuildContext context, MonoLocalizations words, TextStyle style) {
    final geometry = AudioRecorderGeometry(context.mono);
    return ValueListenableBuilder(
      valueListenable: _slide,
      builder: (context, slide, child) => Transform.translate(offset: Offset(slide, 0), child: child),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.slideGap,
        children: [
          IconSize(
            size: geometry.slideIcon,
            child: DefaultTextStyle.merge(
              style: style,
              // The icon points to the end side, thus it turns.
              child: Transform.rotate(angle: math.pi, child: const MonoIcon(MonoIcons.chevronRight)),
            ),
          ),
          Flexible(child: DirectedText(words.audioRecorderSlide, style: style)),
        ],
      ),
    );
  }
}

/// The length of the recording. It has its own state, thus a change builds only this part. It is not a live region: a screen
/// reader reads it when the user goes to it.
class _RecorderTime extends StatefulWidget {
  const _RecorderTime({required this.session, required this.isStopped});

  final RecorderSession<Object> session;
  final bool isStopped;

  @override
  State<_RecorderTime> createState() => _RecorderTimeState();
}

class _RecorderTimeState extends State<_RecorderTime> {
  static const Duration _step = Duration(milliseconds: 200); // ignore-rule: the time between two reads of a clock
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_step, (_) => setState(() {}));
  }

  @override
  void didUpdateWidget(_RecorderTime oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isStopped) _timer.cancel();
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    MonoFormats.of(context).clock(widget.session.length),
    softWrap: false,
    style: textStyleOf(context, MonoTextSize.code, color: context.mono.color.fgStrong, code: true, tabular: true),
  );
}

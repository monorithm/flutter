import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/held_size.dart';
import '../../base/text_style.dart';
import '../../base/written_text.dart';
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
import 'recorder_shown.dart';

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
  ///
  /// The library can need some time for the recording. The user can start the next recording in this time, or close the page.
  /// Thus the call can come after the recorder is gone: look at `mounted` before you change a state.
  final ValueChanged<MonoAudioRecorderRecording<T>> onSend;

  /// The form. Null: hold for the density of a finger, and toggle for the density of a pointer.
  final MonoAudioRecorderForm? form;

  /// The name for a screen reader. The default is "Audio recorder" in the language of the user.
  final String? label;

  /// A control that shares the row with the microphone, for example a message field.
  final Widget? field;

  /// The maximum length. The recording then stops, and the user sends it or cancels it. A change also applies to a recording that
  /// runs.
  final Duration? maxDuration;

  /// Called when the microphone starts to record. One of [onSend], [onCancel], and [onError] always comes after it.
  final VoidCallback? onStart;

  /// Called when a recording ends and nothing goes out, also when the recorder goes away.
  final VoidCallback? onCancel;

  /// Called when a recording cannot start or fails. The row shows the problem and the next step. As [onSend], it can come after
  /// the recorder is gone.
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

  /// A release cancels.
  bool _isArmed = false;

  /// The text in the row at the press. It keeps its space during a hold.
  RecorderMessage? _lastMessage;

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
    _app = AppLifecycleListener(onHide: _session.hide);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A different page covers the recorder, or a different tab is in its place.
    if (!TickerMode.valuesOf(context).enabled || !Visibility.of(context)) scheduleMicrotask(_hide);
  }

  @override
  void didUpdateWidget(MonoAudioRecorder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _session
      ..device = widget.device
      ..maxDuration = widget.maxDuration;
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

  void _hide() {
    if (mounted) _session.hide();
  }

  bool get _hasControls => _session.phase == RecorderPhase.recording && !_session.isHeld;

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
    _arm();
    final words = MonoLocalizations.of(context);
    final message = _session.message;
    final text = message == null ? null : _textOf(message, words);
    final told = text ?? (_session.isStopped ? words.audioRecorderStopped : null);
    if (told != null && told != _told) announce(context, told);
    _told = told;
  }

  /// The control is there after the next frame. A page, a dialog, or a menu above the recorder keeps the focus.
  void _moveFocus(FocusNode node) => SchedulerBinding.instance.addPostFrameCallback((_) {
    if (mounted && node.context != null && !isRecorderCovered(context, evenMenu: true)) node.requestFocus();
  });

  // The session. The end of a recording that the user sent can come after this widget is gone.

  @override
  bool get isShown => mounted && isRecorderShown(context);

  @override
  void onStart() => widget.onStart?.call();

  @override
  void onSend(MonoAudioRecorderRecording<T> recording) {
    if (mounted) emitMoment(context, MonoMoment.send, source: 'audio-recorder');
    widget.onSend(recording);
  }

  @override
  void onCancel() => widget.onCancel?.call();

  @override
  void onProblem(MonoAudioRecorderProblem problem) {
    if (mounted) emitMoment(context, MonoMoment.error, source: 'audio-recorder');
    widget.onError?.call(problem);
  }

  // The finger. The session can end the hold before the finger leaves, for example when a different app comes to the front.

  void _onHold() {
    emitMoment(context, MonoMoment.press, source: 'audio-recorder');
    _slide.value = 0;
    _lastMessage = _session.message;
    _session.hold();
  }

  void _onSlide(double move) {
    if (!_session.isHeld) return;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    // Only a slide to the start side has an effect.
    _slide.value = isRtl ? math.max(0, move) : math.min(0, move);
    if (_arm()) setState(() {});
  }

  /// Reads the slide again. True: a release has a different effect now.
  bool _arm() {
    final isHeld = _session.isHeld;
    final isArmed =
        isHeld &&
        _session.phase == RecorderPhase.recording &&
        _slide.value.abs() >= AudioRecorderGeometry(context.mono).slideCancelDistance;
    if (isArmed == _isArmed) return false;
    _isArmed = isArmed;
    // The end of the hold is not a slide back.
    if (isHeld) emitMoment(context, MonoMoment.threshold, source: 'audio-recorder', variant: isArmed ? 'on' : 'off');
    return true;
  }

  void _onRelease() => _session.release(cancels: _isArmed);

  void _onInterrupt() {
    if (_session.isHeld) _session.interrupt();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.escape || event is KeyUpEvent) return KeyEventResult.ignored;
    if (_session.phase == RecorderPhase.idle) return KeyEventResult.ignored;
    // This Escape closes the candidates of an input method in the field.
    if (WrittenText.focused?.isComposing ?? false) return KeyEventResult.ignored;
    if (event is KeyDownEvent) _session.cancel();
    return KeyEventResult.handled;
  }

  // The look.

  String _textOf(RecorderMessage message, MonoLocalizations words) => switch (message) {
    RecorderHint(again: true) => words.audioRecorderHoldAgain,
    RecorderHint() => words.audioRecorderHint,
    RecorderFailure(problem: MonoAudioRecorderProblem.denied) => words.audioRecorderDenied,
    RecorderFailure(problem: MonoAudioRecorderProblem.noMicrophone) => words.audioRecorderNoMicrophone,
    RecorderFailure(problem: MonoAudioRecorderProblem.notSupported) => words.audioRecorderNotSupported,
    RecorderFailure(problem: MonoAudioRecorderProblem.failed) => words.audioRecorderFailed,
  };

  // During a hold, nothing changes the height of the row: the microphone stays below the finger, and the page around the
  // recorder does not move. Thus the hold has its space before it starts, and the last text keeps its space until the end.

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = AudioRecorderGeometry(mono);
    final words = MonoLocalizations.of(context);
    final form =
        widget.form ?? (mono.density == MonoDensity.touch ? MonoAudioRecorderForm.hold : MonoAudioRecorderForm.toggle);
    // During a hold, the form stays: the finger is on the microphone.
    final isRound = _session.isHeld || form == MonoAudioRecorderForm.hold;
    final isRecording = _session.phase == RecorderPhase.recording;
    final hasControls = _hasControls;
    final field = widget.field;
    final hasMessage = _session.message != null;
    final message = _session.message ?? (_session.isHeld ? _lastMessage : null);
    final messageFill = message is RecorderFailure ? color.dangerSoft : color.raised;
    final text = message == null ? null : _message(context, words, message);
    // With a field, the text is above the row.
    final inside = field == null ? text : null;
    final above = field == null || text == null
        ? null
        : DecoratedBox(
            decoration: BoxDecoration(color: messageFill, borderRadius: BorderRadius.circular(mono.radius.md)),
            child: Padding(padding: EdgeInsets.all(mono.space.x2), child: text),
          );
    final gap = isRound ? geometry.containerHoldGap : geometry.containerToggleGap;
    final hold = isRound && !hasControls ? _hold(context, words, gap) : null;
    final shown = isRecording
        ? hold ?? _controls(context, words, gap)
        : hasMessage
        ? inside
        : null;
    final content = HeldSize(
      alignment: AlignmentDirectional.centerStart,
      others: [if (hold != null && !isRecording) hold, if (inside != null && !hasMessage) inside],
      child: shown ?? const SizedBox.shrink(),
    );
    final row = DecoratedBox(
      decoration: BoxDecoration(
        color: isRecording
            ? color.raised
            : hasMessage && inside != null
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
                    ? content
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
                          content,
                        ],
                      ),
              ),
              if (!hasControls)
                RecorderMicrophone(
                  key: _microphone,
                  isRound: isRound,
                  phase: _session.phase,
                  isHeld: _session.isHeld,
                  focusNode: _microphoneNode,
                  onHold: _onHold,
                  onSlide: _onSlide,
                  onRelease: _onRelease,
                  onInterrupt: _onInterrupt,
                  onPress: _session.press,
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
                  if (above != null) hasMessage ? above : HiddenContent(child: above),
                  row,
                ],
              ),
      ),
    );
  }

  Widget _message(BuildContext context, MonoLocalizations words, RecorderMessage message) {
    final mono = context.mono;
    final openSettings = widget.onOpenSettings;
    final color = message is RecorderFailure ? mono.color.dangerText : mono.color.fgMuted;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: mono.space.x2,
      children: [
        DirectedText(_textOf(message, words), style: textStyleOf(context, MonoTextSize.small, color: color)),
        if (message case RecorderFailure(problem: MonoAudioRecorderProblem.denied) when openSettings != null)
          MonoButton(size: MonoButtonSize.sm, onPressed: openSettings, child: Text(words.audioRecorderOpenSettings)),
      ],
    );
  }

  /// The dot, the time, and the text of a hold.
  Widget _hold(BuildContext context, MonoLocalizations words, double gap) {
    final style = textStyleOf(context, MonoTextSize.small, color: context.mono.color.fgMuted);
    // At rest, it gives only the space for two lines. In a narrow place or with a very large text, a hold can be a high column of
    // short lines, and a row at rest must not have this height.
    final maxLines = _session.phase == RecorderPhase.recording ? null : 2;
    final slide = _slideText(context, words, style, maxLines);
    final stopped = DirectedText(words.audioRecorderStopped, maxLines: maxLines, style: style);
    final release = DirectedText(
      words.audioRecorderRelease,
      maxLines: maxLines,
      align: TextAlign.center,
      style: textStyleOf(context, MonoTextSize.small, color: context.mono.color.dangerText),
    );
    final shown = _isArmed
        ? release
        : _session.isStopped
        ? stopped
        : slide;
    return Row(
      spacing: gap,
      children: [
        ..._time(context, words),
        Expanded(
          child: ClipRect(
            child: HeldSize(
              others: [
                for (final text in [slide, stopped, release])
                  if (text != shown) text,
              ],
              child: shown,
            ),
          ),
        ),
      ],
    );
  }

  /// The dot, the time, and the two controls.
  Widget _controls(BuildContext context, MonoLocalizations words, double gap) {
    final geometry = AudioRecorderGeometry(context.mono);
    return FitRow(
      gap: gap,
      runGap: geometry.containerPadding,
      textWraps: false,
      endAlignment: AlignmentDirectional.centerEnd,
      text: Row(
        spacing: gap,
        children: [
          ..._time(context, words),
          if (_session.isStopped)
            Flexible(
              child: DirectedText(
                words.audioRecorderStopped,
                style: textStyleOf(context, MonoTextSize.small, color: context.mono.color.fgMuted),
              ),
            ),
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
            onPressed: _session.send,
            child: Text(words.audioRecorderSend),
          ),
        ],
      ),
    );
  }

  /// The text follows the finger 1 : 1, also with reduced motion.
  Widget _slideText(BuildContext context, MonoLocalizations words, TextStyle style, int? maxLines) {
    final geometry = AudioRecorderGeometry(context.mono);
    return ValueListenableBuilder(
      valueListenable: _slide,
      builder: (context, slide, child) => Transform.translate(offset: Offset(slide, 0), child: child),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.slideGap,
        children: [
          DefaultTextStyle.merge(
            style: style,
            child: IconSize(
              size: geometry.slideIcon,
              // The icon points to the end side, thus it turns.
              child: Transform.rotate(angle: math.pi, child: const MonoIcon(MonoIcons.chevronRight)),
            ),
          ),
          Flexible(
            child: DirectedText(words.audioRecorderSlide, maxLines: maxLines, style: style),
          ),
        ],
      ),
    );
  }

  /// The sign that the microphone records, and the length of the recording. A change of the length builds only its text. It is not
  /// a live region: a screen reader reads it when the user goes to it.
  List<Widget> _time(BuildContext context, MonoLocalizations words) {
    final mono = context.mono;
    final isOn = !_session.isStopped;
    return [
      Semantics(
        container: isOn,
        image: isOn,
        label: isOn ? words.audioRecorderRecording : null,
        child: DecoratedBox(
          decoration: BoxDecoration(shape: BoxShape.circle, color: isOn ? mono.color.danger : mono.color.fgFaint),
          child: SizedBox.square(dimension: AudioRecorderGeometry(mono).dotSize),
        ),
      ),
      ValueListenableBuilder(
        valueListenable: _session.length,
        builder: (context, length, _) => Text(
          MonoFormats.of(context).clock(length),
          softWrap: false,
          style: textStyleOf(context, MonoTextSize.code, color: mono.color.fgStrong, code: true, tabular: true),
        ),
      ),
    ];
  }
}

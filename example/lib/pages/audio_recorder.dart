import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';
import '../media/sample_microphone.dart';
import '../media/sample_playback.dart';

final page = GalleryPage(title: 'Audio recorder', group: GalleryGroup.media, builder: (context) => const _Page());

class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      GallerySection(
        title: 'Record on a phone',
        children: [
          _Sample(
            form: MonoAudioRecorderForm.hold,
            text: 'Touch and hold the microphone to record. Release to send. Slide to the start side to cancel.',
          ),
        ],
      ),
      GallerySection(
        title: 'Record with a mouse or a keyboard',
        children: [_Sample(form: MonoAudioRecorderForm.toggle, text: 'Select the microphone to start.')],
      ),
      GallerySection(
        title: 'Maximum length: 5 seconds',
        children: [
          _Sample(
            form: MonoAudioRecorderForm.toggle,
            maxDuration: Duration(seconds: 5),
            text: 'At 5 seconds the recording stops and waits.',
          ),
        ],
      ),
      GallerySection(
        title: 'The microphone is blocked',
        children: [
          _Sample(
            form: MonoAudioRecorderForm.toggle,
            problem: MonoAudioRecorderProblem.denied,
            text: 'Select the microphone to see the problem and the next step.',
          ),
        ],
      ),
      GallerySection(
        title: 'With a message field: for a finger, and for a mouse',
        children: [
          _Composer(form: MonoAudioRecorderForm.hold),
          _Composer(form: MonoAudioRecorderForm.toggle),
        ],
      ),
    ],
  );
}

/// A recorder with the recordings that it sent.
class _Sample extends StatefulWidget {
  const _Sample({required this.form, required this.text, this.maxDuration, this.problem});

  final MonoAudioRecorderForm form;
  final String text;
  final Duration? maxDuration;
  final MonoAudioRecorderProblem? problem;

  @override
  State<_Sample> createState() => _SampleState();
}

class _SampleState extends State<_Sample> {
  late final SampleMicrophone _microphone = SampleMicrophone(problem: widget.problem);
  final List<SampleSound> _sent = [];

  @override
  void dispose() {
    for (final sound in _sent) {
      sound.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: context.mono.space.x3,
    children: [
      Text(widget.text, style: galleryStyle(context, MonoTextSize.small, color: context.mono.color.fgMuted)),
      for (final (index, sound) in _sent.indexed) MonoAudioPlayer(label: 'Recording ${index + 1}', playback: sound),
      MonoAudioRecorder(
        device: _microphone,
        form: widget.form,
        maxDuration: widget.maxDuration,
        onOpenSettings: () {},
        onSend: (recording) {
          // The recording can come after the user left the page.
          if (!mounted) return;
          setState(() => _sent.add(SampleSound((recording.duration.inMilliseconds / 1000).ceil())));
        },
      ),
    ],
  );
}

/// A message field in the row of the recorder. It goes away during a recording, and it keeps the text of the user.
class _Composer extends StatefulWidget {
  const _Composer({required this.form});

  final MonoAudioRecorderForm form;

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final SampleMicrophone _microphone = SampleMicrophone();
  final TextEditingController _text = TextEditingController();
  final FocusNode _node = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final style = DefaultTextStyle.of(context).style;
    return ListenableBuilder(
      listenable: _node,
      builder: (context, recorder) => DecoratedBox(
        decoration: BoxDecoration(
          color: mono.color.surface,
          borderRadius: BorderRadius.circular(mono.radius.lg),
          boxShadow: [if (_node.hasFocus) BoxShadow(color: mono.color.ring, spreadRadius: mono.focus.ringWidth)],
        ),
        child: recorder,
      ),
      child: MonoAudioRecorder(
        device: _microphone,
        form: widget.form,
        label: 'Message',
        onSend: (_) {},
        field: ListenableBuilder(
          listenable: Listenable.merge([_text, _node]),
          builder: (context, _) => Stack(
            children: [
              if (_text.text.isEmpty)
                ExcludeSemantics(
                  child: Text('Write a message', style: style.copyWith(color: mono.color.fgMuted)),
                ),
              Semantics(
                label: 'Message',
                child: EditableText(
                  controller: _text,
                  focusNode: _node,
                  style: style.copyWith(color: mono.color.fg),
                  cursorColor: mono.color.fg,
                  backgroundCursorColor: mono.color.fgMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

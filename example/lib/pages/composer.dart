import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Composer', group: GalleryGroup.inputs, builder: (context) => const _Page());

const _comment = MonoComposerMessages(send: 'Send the comment', empty: 'Write a comment first');
const _wait = Duration(milliseconds: 1500);
const _long = '''
The bag arrived today, and I like it very much.
The color is the same as in the video, and the handle is strong.
The inside has one large part and two small ones.
I put a laptop, a book, and a bottle in it.
Next month I will order one more for my sister.
Thank you for the quick delivery.''';

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  final List<String> _comments = ['Is the bag also available in a large size?'];
  final List<String> _messages = [];
  int _tries = 0;
  String? _error;
  String _note = '';

  /// The first time, the server does not answer.
  Future<void> _sendSlowly(String text) async {
    await Future<void>.delayed(_wait);
    _tries += 1;
    if (_tries == 1) throw Exception('The server does not answer');
    if (mounted) setState(() => _messages.add(text));
  }

  /// The app refuses a text with a link, and it tells the cause.
  Future<void> _refuse(String text) async {
    if (!text.contains('://')) return;
    setState(() => _error = 'A comment cannot have a link. Remove the link');
    throw Exception('Refused');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'A comment: Enter sends with a mouse, and Send sends on a phone',
        children: [
          _Thread(
            title: 'Comments',
            texts: _comments,
            composer: MonoComposer(
              label: 'Add a comment',
              messages: _comment,
              onSend: (text) => setState(() => _comments.add(text)),
            ),
          ),
        ],
      ),
      GallerySection(
        title: 'A server that needs time, and that does not answer the first time',
        children: [
          _Thread(
            title: 'Conversation',
            texts: _messages,
            composer: MonoComposer(
              label: 'Write a message',
              initialValue: 'When can I come to the shop?',
              onSend: _sendSlowly,
            ),
          ),
        ],
      ),
      GallerySection(
        title: 'A long text: 5 lines, and 2 lines',
        children: _spaced([
          MonoComposer(label: 'Add a comment', initialValue: _long, onSend: (_) {}),
          MonoComposer(label: 'Add a comment', initialValue: _long, maxLines: 2, onSend: (_) {}),
        ]),
      ),
      GallerySection(
        title: 'With a limit of 60: near the limit, and over it',
        children: _spaced([
          MonoComposer(
            label: 'Add a comment',
            initialValue: 'The counter shows when the limit is near. This is 57 or so.',
            limit: 60,
            onSend: (_) {},
          ),
          MonoComposer(
            label: 'Add a comment',
            initialValue: 'A longer text is not cut. The user makes it shorter, and then sends it.',
            limit: 60,
            onSend: (_) {},
          ),
        ]),
      ),
      GallerySection(
        title: 'An error of the app',
        children: [
          MonoComposer(
            label: 'Add a comment',
            initialValue: 'See https://example.com',
            messages: _comment,
            error: _error,
            onChanged: (_) => setState(() => _error = null),
            onSend: _refuse,
          ),
        ],
      ),
      GallerySection(
        title: 'Disabled',
        children: [
          MonoComposer(
            label: 'Add a comment',
            enabled: false,
            disabledReason: 'Sign in to write a comment.',
            onSend: (_) {},
          ),
        ],
      ),
      GallerySection(
        title: 'In a form',
        children: [
          MonoForm(
            submitLabel: 'Save the draft',
            onSubmit: (data) {
              setState(() => _note = '${data['note']}');
              return MonoForm.stopped;
            },
            secondary: [
              Builder(
                builder: (context) => MonoButton(
                  variant: MonoButtonVariant.ghost,
                  onPressed: MonoForm.of(context).reset,
                  child: const Text('Reset'),
                ),
              ),
            ],
            children: [
              MonoComposer(
                label: 'Write a note',
                name: 'note',
                initialValue: 'Ring the bell two times.',
                onSend: (text) => setState(() => _note = text),
              ),
              if (_note.isNotEmpty) MonoText(_note, size: MonoTextSize.small),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Right to left',
        children: [
          // The part has its own node, thus a screen reader also reads its controls from right to left.
          Semantics(
            container: true,
            explicitChildNodes: true,
            textDirection: TextDirection.rtl,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                spacing: 16,
                children: [
                  MonoComposer(label: '\u0623\u0636\u0641 \u062a\u0639\u0644\u064a\u0642\u064b\u0627', onSend: (_) {}),
                  MonoComposer(
                    label: '\u0623\u0636\u0641 \u062a\u0639\u0644\u064a\u0642\u064b\u0627',
                    initialValue: 'Is this bag available in blue?',
                    onSend: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ],
  );

  static List<Widget> _spaced(List<Widget> composers) => [Column(spacing: 16, children: composers)];
}

/// The composer is directly below a title and its list, because its label shows only in the empty field.
class _Thread extends StatelessWidget {
  const _Thread({required this.title, required this.texts, required this.composer});

  final String title;
  final List<String> texts;
  final Widget composer;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [MonoHeading(title, level: 3), for (final text in texts) MonoText(text), composer],
  );
}

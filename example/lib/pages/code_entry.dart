import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Code entry',
  group: GalleryGroup.inputs,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(title: 'The correct code is 123456', children: [_Check()]),
      GallerySection(
        title: 'States',
        children: [
          _States([
            MonoCodeEntry(label: 'Some digits', initialValue: '123', help: 'We sent the code to your email address'),
            MonoCodeEntry(label: 'An error', initialValue: '123450', error: 'Type the code again, or get a new code'),
            MonoCodeEntry(label: 'Disabled', enabled: false, disabledReason: 'Wait 30 seconds, then get a new code'),
            MonoCodeEntry(label: 'Four boxes', length: 4),
          ]),
        ],
      ),
    ],
  ),
);

class _States extends StatelessWidget {
  const _States(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: context.mono.space.x4, children: children);
}

class _Check extends StatefulWidget {
  const _Check();

  @override
  State<_Check> createState() => _CheckState();
}

class _CheckState extends State<_Check> {
  String? _error;

  Future<bool> _examine(String code) async {
    await Future<void>.delayed(const Duration(seconds: 1));
    final isCorrect = code == '123456';
    if (mounted) setState(() => _error = isCorrect ? null : 'Type the code again, or get a new code');
    return isCorrect;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: context.mono.space.x2,
    children: [
      MonoCodeEntry(error: _error, onComplete: _examine, timer: 'Send a new code in 0:42'),
      MonoButton(variant: MonoButtonVariant.ghost, onPressed: () {}, child: const Text('Change number')),
    ],
  );
}

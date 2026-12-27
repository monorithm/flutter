import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';

import '../gallery.dart';

const _sample = '''
**Red** and white cotton, by the yard. The colors are strong and do not run, and the cloth keeps its shape after a wash.

- Width: 45 inches
- Color: red and white
  - Also in *blue*
- Quantity: 6 yards

Sew it by hand or by machine. Use the code `COTTON-6` for ~~six~~ seven yards.

> The cloth is thick, and the color stayed after ten washes.

```
SKU: COTTON-6
Bale: 24 pieces
```
''';

final page = GalleryPage(
  title: 'Rich text editor',
  group: GalleryGroup.inputs,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(title: 'With a text', children: [_Saved()]),
      GallerySection(
        title: 'Empty, with a limit',
        children: [
          MonoRichTextEditor(label: 'Notes', optional: true, placeholder: 'Write a note', limit: 60, name: 'notes'),
        ],
      ),
      GallerySection(
        title: 'In a narrow column',
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SizedBox(
              width: 280,
              child: MonoRichTextEditor(label: 'Short note', name: 'short', initialValue: '**Cotton**, by the yard.'),
            ),
          ),
        ],
      ),
      GallerySection(
        title: 'Error',
        children: [
          MonoRichTextEditor(
            label: 'Answer',
            help: 'One or two sentences.',
            error: 'Write an answer of 20 characters or more.',
            initialValue: 'Yes.',
          ),
        ],
      ),
      GallerySection(
        title: 'Disabled',
        children: [
          MonoRichTextEditor(
            label: 'Terms',
            enabled: false,
            disabledReason: 'Publish the sample shop first.',
            initialValue: 'The buyer pays for the **return**.',
          ),
        ],
      ),
      GallerySection(
        title: 'Read only',
        children: [MonoRichTextEditor(label: 'Saved description', readOnly: true, initialValue: _sample)],
      ),
    ],
  ),
);

class _Saved extends StatefulWidget {
  const _Saved();

  @override
  State<_Saved> createState() => _SavedState();
}

class _SavedState extends State<_Saved> {
  String _value = _sample;
  MonoRichTextEditorDetail? _detail;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final detail = _detail;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: mono.space.x3,
      children: [
        MonoRichTextEditor(
          label: 'Description',
          help: 'Tell the buyer about the size, the material, and the care.',
          placeholder: 'Write a description',
          value: _value,
          onChanged: (value) => setState(() => _value = value),
          onDetailChanged: (detail) => setState(() => _detail = detail),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: mono.space.x10 * 6),
          child: DecoratedBox(
            decoration: BoxDecoration(color: mono.color.selected, borderRadius: BorderRadius.circular(mono.radius.md)),
            child: SingleChildScrollView(
              padding: EdgeInsets.all(mono.space.x3),
              child: MonoText(_value, size: MonoTextSize.small, color: MonoTextColor.secondary),
            ),
          ),
        ),
        MonoText(
          detail == null ? 'No change' : '${detail.count} characters',
          size: MonoTextSize.small,
          color: MonoTextColor.muted,
        ),
      ],
    );
  }
}

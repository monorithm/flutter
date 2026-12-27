import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Checkbox',
  group: GalleryGroup.inputs,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'States',
        children: [
          GalleryFields([
            MonoCheckbox(label: 'Send me a copy', help: 'To the address of your account', initialValue: true),
            MonoCheckbox(label: 'Remember this device'),
            MonoCheckbox(label: 'I accept the terms', isRequired: true),
            MonoCheckbox(
              label: 'I read the notice',
              isRequired: true,
              error: 'Read the notice, then select this option',
            ),
            MonoCheckbox(
              label: 'Share the usage data',
              enabled: false,
              disabledReason: 'Your organization controls this option',
            ),
          ]),
        ],
      ),
      GallerySection(title: 'Mixed', children: [_Files()]),
    ],
  ),
);

class _Files extends StatefulWidget {
  const _Files();

  @override
  State<_Files> createState() => _FilesState();
}

class _FilesState extends State<_Files> {
  static const _names = ['Photos', 'Videos', 'Documents'];
  Set<String> _selected = {'Photos'};

  @override
  Widget build(BuildContext context) => Column(
    spacing: context.mono.space.x3,
    children: [
      MonoCheckbox(
        label: 'All files',
        help: '${_selected.length} of ${_names.length} selected',
        value: _selected.length == _names.length,
        mixed: _selected.isNotEmpty && _selected.length < _names.length,
        onChanged: (all) => setState(() => _selected = all ? {..._names} : {}),
      ),
      for (final name in _names)
        MonoCheckbox(
          nested: true,
          label: name,
          value: _selected.contains(name),
          onChanged: (yes) => setState(() => _selected = {..._selected.where((other) => other != name), if (yes) name}),
        ),
    ],
  );
}

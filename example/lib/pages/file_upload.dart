import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';
import '../samples.dart';

final page = GalleryPage(title: 'File upload', group: GalleryGroup.media, builder: (context) => const _Page());

MonoUploadFile _photo(int number, {String? name}) => MonoUploadFile(
  name: name ?? 'photo-$number.jpg',
  size: 2400000,
  preview: SampleImage(number, width: 240, height: 240),
  data: number,
);

var _next = 0;

/// The place for the file picker of an app, for example of the package `image_picker` or `file_selector`. This page has no
/// package for it, thus each press gives the next sample.
Future<List<MonoUploadFile>> _pick(MonoPickRequest request) async {
  final samples = [
    [_photo(11, name: 'front.jpg'), _photo(12, name: 'back-side-with-the-label.jpg')],
    [_photo(13, name: 'fail.jpg')],
    [const MonoUploadFile(name: 'large.jpg', size: 18000000, data: 0)],
    [
      const MonoUploadFile(name: 'clip.mp4', size: 24000000, length: Duration(seconds: 42), data: 0),
      const MonoUploadFile(name: 'tour.mp4', size: 60000000, length: Duration(seconds: 75), data: 0),
    ],
    [const MonoUploadFile(name: 'order-10482.pdf', size: 240000, data: 0)],
  ];
  final files = samples[_next++ % samples.length];
  return request.multiple ? files : [files.first];
}

/// The files that failed one time.
final _failed = <String>{};

/// The place for the server of an app: 3 seconds, and then 1.5 seconds of processing. "fail.jpg" fails one time.
Future<MonoUploadResult?> _upload(MonoUploadFile file, MonoUploadControls controls) async {
  for (var part = 1; part <= 20; part++) {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    // The user removed the file: an app stops its request here.
    if (controls.isCanceled) return null;
    controls.progress(part / 20);
    if (part == 13 && file.name.startsWith('fail') && _failed.add(file.name)) throw const _NoConnection();
  }
  await Future<void>.delayed(const Duration(milliseconds: 1500));
  return MonoUploadResult(value: file.name);
}

class _NoConnection implements Exception {
  const _NoConnection();
}

List<MonoUploadItem> _photos(int count) => [
  for (var number = 1; number <= count; number++) MonoUploadItem(id: number, file: _photo(number), value: number),
];

final _states = [
  MonoUploadItem(
    id: 'front',
    file: _photo(1, name: 'front.jpg'),
  ),
  const MonoUploadItem(
    id: 'back',
    file: MonoUploadFile(name: 'back-side-with-the-label.jpg', preview: SampleImage(2, width: 240, height: 240)),
    state: MonoUploadState.uploading,
    progress: 0.64,
  ),
  const MonoUploadItem(
    id: 'demo',
    file: MonoUploadFile(name: 'demo.mp4'),
    state: MonoUploadState.processing,
  ),
  const MonoUploadItem(
    id: 'side',
    file: MonoUploadFile(name: 'side.jpg', data: 0),
    state: MonoUploadState.failed,
  ),
  const MonoUploadItem(
    id: 'heic',
    file: MonoUploadFile(name: 'photo-of-the-detail.heic'),
  ),
  const MonoUploadItem(
    id: 'clip',
    file: MonoUploadFile(name: 'clip.mp4', length: Duration(seconds: 42)),
  ),
  const MonoUploadItem(
    id: 'large',
    file: MonoUploadFile(name: 'large.jpg', size: 18000000),
    state: MonoUploadState.refused,
    problem: MonoUploadProblem.tooLarge(15000000),
  ),
  const MonoUploadItem(
    id: 'long',
    file: MonoUploadFile(name: 'tour.mp4', length: Duration(seconds: 75)),
    state: MonoUploadState.refused,
    problem: MonoUploadProblem.tooLong(Duration(seconds: 60)),
  ),
];

class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const GallerySection(title: 'An upload: each press on the button gives a different sample', children: [_Live()]),
      GallerySection(
        title: 'A new sequence: drag, or select a file and its position',
        children: [MonoFileUpload(label: 'Photos', onPick: _pick, onUpload: _upload, initialValue: _photos(5))],
      ),
      const GallerySection(title: 'The help text, and an error of the form', children: [_WithError()]),
      GallerySection(
        title: 'Optional, and disabled with its cause',
        children: [
          GalleryFields([
            const MonoFileUpload(
              label: 'Photos',
              optional: true,
              onPick: _pick,
              onUpload: _upload,
              error: 'Add a photo or remove this section',
            ),
            MonoFileUpload(
              label: 'Photos',
              onPick: _pick,
              onUpload: _upload,
              initialValue: _photos(2),
              enabled: false,
              disabledReason: 'The files cannot change after the post is sent.',
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'States',
        children: [MonoFileUpload(label: 'States', onPick: _pick, onUpload: _upload, initialValue: _states)],
      ),
      const GallerySection(
        title: 'Documents: PDF files and images, two files at most',
        children: [
          MonoFileUpload(
            label: 'Documents',
            onPick: _pick,
            onUpload: _upload,
            types: ['.pdf', 'image/jpeg', 'image/png'],
            limits: MonoUploadLimits(count: 2, fileBytes: 5000000),
            initialValue: [
              MonoUploadItem(
                id: 'pdf',
                file: MonoUploadFile(name: 'registration-certificate-2026.pdf'),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

class _Live extends StatefulWidget {
  const _Live();

  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  List<MonoUploadItem> _items = const [];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [
      MonoFileUpload(
        label: 'Photos and videos',
        onPick: _pick,
        onUpload: _upload,
        onChanged: (items) => setState(() => _items = items),
      ),
      Text(
        _items.isEmpty
            ? 'No file.'
            : MonoUploadItem.areComplete(_items)
            ? 'Each file is ready.'
            : 'Some files are not complete.',
      ),
    ],
  );
}

class _WithError extends StatefulWidget {
  const _WithError();

  @override
  State<_WithError> createState() => _WithErrorState();
}

class _WithErrorState extends State<_WithError> {
  List<MonoUploadItem> _items = _photos(2);
  bool _sent = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 16,
    children: [
      MonoFileUpload(
        label: 'Photos of the item',
        onPick: _pick,
        onUpload: _upload,
        limits: const MonoUploadLimits(count: 6),
        help: 'Four photos or more give a better result.',
        error: !_sent
            ? null
            : switch (_items.length) {
                0 => 'Add three photos',
                1 => 'Add two more photos',
                2 => 'Add one more photo',
                _ => null,
              },
        value: _items,
        onChanged: (items) => setState(() => _items = items),
      ),
      MonoButton(size: MonoButtonSize.sm, onPressed: () => setState(() => _sent = true), child: const Text('Send')),
    ],
  );
}

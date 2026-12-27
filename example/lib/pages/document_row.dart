import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Document row', group: GalleryGroup.media, builder: (context) => const _Page());

void _nothing() {}

const _rows = [
  MonoDocumentRow(
    key: ValueKey(1),
    name: 'payout-statement-october-2026.pdf',
    size: 240000,
    details: '3 pages',
    onView: _nothing,
    onDownload: _nothing,
  ),
  MonoDocumentRow(
    key: ValueKey(2),
    name: 'orders-october-2026.csv',
    size: 18000,
    details: '214 rows',
    onView: _nothing,
    onDownload: _nothing,
  ),
  MonoDocumentRow.uploading(
    key: ValueKey(3),
    name: 'delivery-note-10482.pdf',
    size: 240000,
    uploaded: 96000,
    onCancel: _nothing,
  ),
  MonoDocumentRow.examining(key: ValueKey(4), name: 'receipt-10482.jpg'),
  MonoDocumentRow.refused(
    key: ValueKey(5),
    name: 'price-list.docx',
    error: 'You cannot use this file type. Use PDF, JPG, or PNG.',
    onRemove: _nothing,
  ),
  MonoDocumentRow.failed(key: ValueKey(6), name: 'contract-signed.pdf', onRetry: _nothing, onRemove: _nothing),
];

class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      GallerySection(
        title: 'States',
        children: [MonoDocumentList(label: 'Files', children: _rows)],
      ),
      GallerySection(
        title: 'In a card, with flush: the rows are in line with the title',
        children: [
          MonoCard(
            children: [
              MonoCardHeader(title: 'Statements', headingLevel: 3),
              MonoCardBody(
                child: MonoDocumentList(label: 'Statements', flush: true, children: _rows),
              ),
            ],
          ),
        ],
      ),
      GallerySection(title: 'An upload, from the start to the end', children: [_LiveUpload()]),
      GallerySection(
        title: 'In 300 px: the name is cut in the middle',
        children: [
          SizedBox(
            width: 300,
            child: MonoDocumentList(label: 'Files in a narrow list', children: _rows),
          ),
        ],
      ),
    ],
  );
}

enum _Step { uploading, examining, ready, failed }

class _LiveUpload extends StatefulWidget {
  const _LiveUpload();

  @override
  State<_LiveUpload> createState() => _LiveUploadState();
}

class _LiveUploadState extends State<_LiveUpload> {
  static const _name = 'monthly-report-with-a-long-name-2026.pdf';
  static const _size = 4800000;
  static const _key = ValueKey('live');
  Timer? _timer;
  int _uploaded = 0;
  _Step _step = _Step.uploading;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _uploaded = 0;
    _step = _Step.uploading;
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) => setState(_send));
  }

  void _send() {
    _uploaded += 320000;
    if (_uploaded < _size) return;
    _timer?.cancel();
    _step = _Step.examining;
    _timer = Timer(const Duration(seconds: 2), () => setState(() => _step = _Step.ready));
  }

  void _cancel() {
    _timer?.cancel();
    setState(() => _step = _Step.failed);
  }

  @override
  Widget build(BuildContext context) => MonoDocumentList(
    label: 'Uploads',
    children: [
      switch (_step) {
        _Step.uploading => MonoDocumentRow.uploading(
          key: _key,
          name: _name,
          size: _size,
          uploaded: _uploaded,
          onCancel: _cancel,
        ),
        _Step.examining => const MonoDocumentRow.examining(key: _key, name: _name),
        _Step.ready => const MonoDocumentRow(
          key: _key,
          name: _name,
          size: _size,
          details: '12 pages',
          onView: _nothing,
          onDownload: _nothing,
        ),
        _Step.failed => MonoDocumentRow.failed(
          key: _key,
          name: _name,
          error: 'You stopped the upload.',
          onRetry: () => setState(_start),
          onRemove: () => setState(_start),
        ),
      },
    ],
  );
}

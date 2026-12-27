import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';
import '../samples.dart';

final page = GalleryPage(title: 'Document viewer', group: GalleryGroup.media, builder: (context) => const _Page());

const _months = [
  ...['January', 'February', 'March', 'April', 'May', 'June'],
  ...['July', 'August', 'September', 'October', 'November', 'December'],
];

/// One page of the sample statement: a table with four months.
class _Statement extends StatelessWidget {
  const _Statement(this.part);

  final int part;

  @override
  Widget build(BuildContext context) {
    final formats = MonoFormats.of(context);
    final line = BorderSide(color: context.mono.color.lineSubtle);
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          const MonoText('Yearly statement 2026', size: MonoTextSize.title3, strong: true),
          MonoText(
            'Part ${part + 1} of 3. This page is a widget of the app, thus its text stays sharp at each zoom.',
            size: MonoTextSize.small,
            color: MonoTextColor.secondary,
          ),
          Column(
            children: [
              for (var i = part * 4; i < part * 4 + 4; i++)
                DecoratedBox(
                  decoration: BoxDecoration(border: Border(bottom: line)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(child: MonoText(_months[i], size: MonoTextSize.small, strong: true)),
                        MonoText(
                          formats.number(1240 + i * 85, minDecimals: 2),
                          size: MonoTextSize.small,
                          tabular: true,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const MonoText(
            'The amounts are samples. Page Down goes to the next page. The plus and minus keys change the zoom, and the 0 key '
            'goes back to 100 %.',
            size: MonoTextSize.small,
            color: MonoTextColor.secondary,
          ),
        ],
      ),
    );
  }
}

/// One page of the sample plan: the app draws it again for each zoom, as a package for PDF files does.
class _Plan extends StatelessWidget {
  const _Plan(this.zoom);

  final double zoom;

  @override
  Widget build(BuildContext context) {
    final side = (400 * zoom).round();
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          MonoText('A drawing for ${MonoFormats.of(context).percent(zoom)}', size: MonoTextSize.title3, strong: true),
          AspectRatio(
            aspectRatio: 1,
            child: Image(
              image: SampleImage(2, width: side, height: side),
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
          ),
          MonoText(
            'This image has $side pixels at each side. The page gets the zoom when the motion ends.',
            size: MonoTextSize.small,
            color: MonoTextColor.secondary,
          ),
        ],
      ),
    );
  }
}

final _statement = [
  for (var part = 0; part < 3; part++)
    MonoDocumentPage.rendered(_Statement(part), label: 'Months ${part * 4 + 1} to ${part * 4 + 4}'),
];
final _photos = [
  for (var i = 1; i <= 5; i++)
    MonoDocumentPage.image(SampleImage(i, height: 1131), size: const Size(800, 1131), alt: 'Sample $i'),
];
final _plan = [MonoDocumentPage.builder((context, zoom) => _Plan(zoom), label: 'Plan of the garden')];
const _mixed = [
  MonoDocumentPage.image(SampleImage(3, width: 1200), size: Size(1200, 800)),
  MonoDocumentPage.image(BrokenImage(), size: Size(800, 1131)),
  MonoDocumentPage.image(SampleImage(6)),
];

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  String _last = 'No press';

  Widget _button(
    String text,
    String name,
    FutureOr<List<MonoDocumentPage>> Function() Function() pages, {
    bool shares = true,
  }) => MonoButton(
    onPressed: () => showMonoDocumentViewer(
      context: context,
      name: name,
      loadPages: pages(),
      onDownload: () => setState(() => _last = 'Download'),
      onShare: shares ? (origin) => setState(() => _last = 'Share') : null,
    ),
    child: Text(text),
  );

  /// The first attempt gives an error, and the second one gives the pages.
  static FutureOr<List<MonoDocumentPage>> Function() _second() {
    var attempts = 0;
    return () => attempts++ == 0 ? throw Exception('No connection') : _statement;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      GallerySection(
        title: 'Rendered pages, images, a long file name, and a page that the app draws for the zoom',
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _button(
                'View the statement',
                'yearly-statement-2026.pdf',
                () =>
                    () => _statement,
              ),
              _button(
                'View the photos',
                'photos-of-the-summer-workshop-in-the-garden-2026.pdf',
                () =>
                    () => _photos,
              ),
              _button(
                'View one image',
                'receipt.jpg',
                () =>
                    () => const [
                      MonoDocumentPage.image(SampleImage(5, width: 600, height: 1500), size: Size(600, 1500)),
                    ],
                shares: false,
              ),
              _button(
                'View the plan',
                'plan.pdf',
                () =>
                    () => _plan,
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'The states: a page that cannot load, a document that loads, and a document that cannot load',
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _button(
                'One page fails',
                'three-sizes.pdf',
                () =>
                    () => _mixed,
              ),
              _button(
                'Loading',
                'large-report.pdf',
                () =>
                    () => Completer<List<MonoDocumentPage>>().future,
              ),
              _button('Failed', 'old-contract.pdf', _second),
            ],
          ),
        ],
      ),
      MonoText('Last action of a viewer: $_last', size: MonoTextSize.small, color: MonoTextColor.secondary),
    ],
  );
}

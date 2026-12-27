import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

const _sizes = [
  (MonoTextSize.display, 'The head of a profile'),
  (MonoTextSize.title1, 'The title of a page'),
  (MonoTextSize.title2, '1,240.00'),
  (MonoTextSize.title3, 'The title of a section'),
  (MonoTextSize.bodyStrong, 'The name of a group'),
  (MonoTextSize.body, 'A text in the body size. It is the default.'),
  (MonoTextSize.small, 'A detail or a help text'),
  (MonoTextSize.caption, 'Updated 5 minutes ago'),
];

const _colors = [
  (null, 'The text color'),
  (MonoTextColor.strong, 'The strong text color'),
  (MonoTextColor.secondary, 'The secondary text color'),
  (MonoTextColor.muted, 'The muted text color'),
  (MonoTextColor.success, 'In stock'),
  (MonoTextColor.warning, 'Only 2 left'),
  (MonoTextColor.danger, 'Not in stock'),
];

/// The changes are saved, in some languages. Each one has a different script.
const _scripts = [
  ('de', 'Ihre \u00c4nderungen sind gespeichert.'),
  (
    'ru',
    '\u0412\u0430\u0448\u0438 \u0438\u0437\u043c\u0435\u043d\u0435\u043d\u0438\u044f '
        '\u0441\u043e\u0445\u0440\u0430\u043d\u0435\u043d\u044b.',
  ),
  ('ar', '\u062a\u0645 \u062d\u0641\u0638 \u0627\u0644\u062a\u063a\u064a\u064a\u0631\u0627\u062a.'),
  ('he', '\u05d4\u05e9\u05d9\u05e0\u05d5\u05d9\u05d9\u05dd \u05e0\u05e9\u05de\u05e8\u05d5.'),
  (
    'hi',
    '\u0906\u092a\u0915\u0947 \u092c\u0926\u0932\u093e\u0935 \u0938\u0939\u0947\u091c \u0932\u093f\u090f '
        '\u0917\u090f \u0939\u0948\u0902\u0964',
  ),
  (
    'th',
    '\u0e1a\u0e31\u0e19\u0e17\u0e36\u0e01\u0e01\u0e32\u0e23\u0e40\u0e1b\u0e25\u0e35\u0e48\u0e22\u0e19'
        '\u0e41\u0e1b\u0e25\u0e07\u0e41\u0e25\u0e49\u0e27',
  ),
  ('ja', '\u5909\u66f4\u3092\u4fdd\u5b58\u3057\u307e\u3057\u305f\u3002'),
];

const _orders = '\u0627\u0644\u0637\u0644\u0628\u0627\u062a';

final page = GalleryPage(
  title: 'Text',
  group: GalleryGroup.display,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Type scale',
        children: [
          for (final (size, words) in _sizes) MonoText(words, size: size, tabular: size == MonoTextSize.title2),
        ],
      ),
      GallerySection(
        title: 'Colors',
        children: [for (final (color, words) in _colors) MonoText(words, color: color)],
      ),
      GallerySection(
        title: 'Headings and links',
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: context.mono.space.x3,
              children: [
                const MonoHeading('Orders to send', level: 3),
                MonoTextLink('View all', onPressed: () {}),
              ],
            ),
          ),
          MonoTextLink('Help', color: MonoTextLinkColor.secondary, onPressed: () {}),
          MonoText.rich([
            const MonoSpan('The bag is for '),
            const MonoSpan('Sam Rivera', strong: true),
            const MonoSpan('. Read the '),
            MonoSpan.link('delivery rules', onPressed: () {}),
            const MonoSpan(' before you send it.'),
          ]),
          SizedBox(
            width: double.infinity,
            child: MonoText.rich(
              [
                const MonoSpan('When you continue, you accept the '),
                MonoSpan.link('Terms', onPressed: () {}),
                const MonoSpan(' and the '),
                MonoSpan.link('Privacy policy', onPressed: () {}),
                const MonoSpan('.'),
              ],
              size: MonoTextSize.small,
              color: MonoTextColor.muted,
              textAlign: TextAlign.center,
            ),
          ),
          const MonoText.rich([MonoSpan('Send it '), MonoSpan('today', emphasis: true), MonoSpan(', not tomorrow.')]),
        ],
      ),
      GallerySection(
        title: 'Lines',
        children: [
          MonoText('One line ends with an ellipsis when the text is longer than the line. ' * 2, maxLines: 1),
          MonoText(
            'Two lines, and then an ellipsis. Assistive technology reads the full text. ' * 4,
            maxLines: 2,
            color: MonoTextColor.secondary,
          ),
          MonoText.rich([
            const MonoSpan('This text has a limit of one line. With a keyboard, go to the link in its last line: '),
            MonoSpan.link('delivery rules', onPressed: () {}),
          ], maxLines: 1),
        ],
      ),
      GallerySection(
        title: 'Scripts',
        children: [
          for (final (language, words) in _scripts)
            Directionality(
              textDirection: language == 'ar' || language == 'he' ? TextDirection.rtl : TextDirection.ltr,
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MonoHeading(words, level: 3, size: MonoTextSize.title2, locale: Locale(language)),
                    MonoText(words, locale: Locale(language)),
                    MonoText('Inter 123, $language', size: MonoTextSize.caption, color: MonoTextColor.muted),
                  ],
                ),
              ),
            ),
          const MonoText.rich([
            MonoSpan('Text with a part in Arabic: '),
            MonoSpan(_orders, locale: Locale('ar')),
            MonoSpan('. It has no letter spacing.'),
          ]),
        ],
      ),
    ],
  ),
);

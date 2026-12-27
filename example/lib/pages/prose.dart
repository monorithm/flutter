import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Prose', group: GalleryGroup.display, builder: (context) => const _Page());

const _saved = '''
A bag of **heavy cotton** with a *flat base*.

- Two handles of **soft webbing**
- Space for a 15-inch computer
  - Also for a folder
  - Not for a 17-inch computer
- Each color is *a small series*

Price before: ~~\u20ac 30.00~~. Now: \u20ac 24.00.

1. Empty the two pockets.
2. Wash the bag at 30 degrees.
3. Let it dry in the air.

> This is the only bag that I use for work.

Enter the code `SAMPLE10` for 10% off.

```
SKU       CB-120-GRN-M
Material  heavy cotton, polyester webbing, steel, and a lining with a pocket for keys and cards
```''';

const _arabic = '''
\u062d\u0642\u064a\u0628\u0629 \u0645\u0646 **\u0627\u0644\u0642\u0635\u0628** \u0645\u0635\u0646\u0648\u0639\u0629 *\u0628\u0627\u0644\u064a\u062f*.

- \u0645\u0635\u0646\u0648\u0639\u0629 \u0628\u0627\u0644\u064a\u062f
- \u062e\u0641\u064a\u0641\u0629

> \u0623\u062d\u0645\u0644\u0647\u0627 \u0643\u0644 \u064a\u0648\u0645.''';

const _unsafe = '# A heading, [a link](https://example.com), and <img src="x" onerror="alert(1)"> stay as text.';

const _light = MonoProseRun('\u8efd\u3044', italic: true, locale: Locale('ja'));

class _Page extends StatelessWidget {
  const _Page();

  static Widget _section(String title, Widget text) => GallerySection(
    title: title,
    children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: MonoCard(children: [text]),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _section('The saved text of a user', const MonoProse(_saved)),
      _section(
        'The text of the app',
        const MonoProse.blocks([
          MonoProseBlock.paragraph([
            MonoProseRun('Send the parcel back in '),
            MonoProseRun('30 days', bold: true),
            MonoProseRun('. The label is in the box.'),
          ]),
          MonoProseBlock.numbers([
            MonoProseItem([MonoProseRun('Print the label.')]),
            MonoProseItem([MonoProseRun('Close the box.')]),
          ]),
        ]),
      ),
      _section('A right-to-left text', const MonoProse(_arabic, locale: Locale('ar'))),
      _section(
        'An italic word in a script with no italic form',
        const MonoProse.blocks([
          MonoProseBlock.paragraph([
            _light,
            MonoProseRun('\u5e03\u306e\u30d0\u30c3\u30b0\u3002', locale: Locale('ja')),
            MonoProseRun('Made by hand', italic: true),
            MonoProseRun('\u3002', locale: Locale('ja')),
          ]),
          MonoProseBlock.paragraph([
            MonoProseRun('The word '),
            _light,
            MonoProseRun(' tells that the bag is '),
            MonoProseRun('light', italic: true),
            MonoProseRun('.'),
          ]),
        ]),
      ),
      _section('Marks that are not one of the eight formats', const MonoProse(_unsafe)),
    ],
  );
}

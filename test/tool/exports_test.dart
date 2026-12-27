import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/clauses.dart' show commentOrText;
import '../../tool/exports.dart';

void main() {
  late Directory root;

  void write(String path, [String text = '']) => File('${root.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  void component(String name) => write('lib/src/components/$name/$name.dart', '// $name');

  List<String> lines(Exports exports, String path) => [
    for (final line in exports.texts[path]!.split('\n'))
      if (line.startsWith('export ') || line.startsWith('  ')) line.trim(),
  ];

  setUp(() {
    root = Directory.systemTemp.createTempSync('monorithm_ui_exports_test_');
    write('lib/src/theme/mono_theme.dart');
    write('lib/src/tokens/tokens.g.dart');
    write('lib/src/icons/icon_data.dart');
    write('lib/src/icons/icons.g.dart');
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('exports/empty: with no component, only the theme, the tokens, and the '
      'icons have a library', () {
    final exports = exportsOf(root.path, baseFiles: [], excluded: {});
    expect(lines(exports, 'lib/monorithm_ui.dart'), [
      "export 'src/theme/mono_theme.dart' hide ThemeScope, ThemeValues;",
      "export 'src/tokens/tokens.g.dart' hide designVersion;",
    ]);
    expect(lines(exports, 'lib/icons.dart'), [
      "export 'src/icons/icon_data.dart';",
      "export 'src/icons/icons.g.dart';",
    ]);
    for (final path in ['lib/charts.dart', 'lib/rich_text.dart', 'lib/media.dart', 'example/lib/pages.g.dart']) {
      expect(exports.texts, containsPair(path, isNull));
    }
    expect(exports.missing, isEmpty);
  });

  test('exports/libraries: each component is in one library', () {
    const separate = {
      'lib/charts.dart': ['chart'],
      'lib/media.dart': ['audio_player', 'audio_recorder', 'document_viewer', 'feed_video', 'gallery', 'video_player'],
      'lib/rich_text.dart': ['prose', 'rich_text_editor'],
    };
    ['switch', 'button', ...separate.values.expand((e) => e)].forEach(component);
    // A private file of a component.
    write('lib/src/components/button/button_look.dart');

    final exports = exportsOf(root.path, baseFiles: [], excluded: {});
    expect(lines(exports, 'lib/monorithm_ui.dart').take(2), [
      "export 'src/components/button/button.dart';",
      "export 'src/components/switch/switch.dart';",
    ]);
    expect(lines(exports, 'lib/monorithm_ui.dart'), hasLength(4));
    for (final MapEntry(key: path, value: names) in separate.entries) {
      expect(lines(exports, path), [for (final name in names) "export 'src/components/$name/$name.dart';"]);
    }
  });

  test('exports/names: the main library names each other library that is there', () {
    component('chart');
    final text = exportsOf(root.path, baseFiles: [], excluded: {}).texts['lib/monorithm_ui.dart'];
    expect(text, contains('/// - `package:monorithm_ui/icons.dart`: The icons of the design.\n'));
    expect(text, contains('/// - `package:monorithm_ui/charts.dart`: The chart of the design.\nlibrary;'));
    expect(text, isNot(contains('media.dart')));
  });

  test(
    'exports/prefix: each name that an app gets has the word Mono, thus it is not the name of a part of the app',
    () {
      final export = RegExp(r"^export '([^']+)'(?: (show|hide) ([^;]+))?;", multiLine: true);
      // The formatter puts each declaration of a file at the start of a line.
      final type = RegExp(
        r'^(?:(?:abstract|base|final|interface|mixin|sealed) )*(?:class|enum|extension(?: type(?: const)?)?|mixin|typedef) (\w+)',
        multiLine: true,
      );
      final other = RegExp(
        r'^(?!(?:abstract|base|class|enum|export|extension|final class|import|interface|library|mixin|part|sealed|typedef)\b)'
        r'\w[^=;{\n]*? (\w+)(?:<[^(\n]*>)?(?:\(| =|;| \{)',
        multiLine: true,
      );
      final names = <String, List<String>>{};
      for (final text in exportsOf('.').texts.values.nonNulls.where((text) => text.contains('\nlibrary;'))) {
        for (final match in export.allMatches(text)) {
          final file = File('lib/${match[1]}').readAsStringSync().replaceAll(commentOrText, ' ');
          final listed = {...?match[3]?.split(', ')};
          names[match[1]!] = [
            for (final name in [type, other].expand((each) => each.allMatches(file)).map((match) => match[1]!))
              if (!name.startsWith('_') && (match[2] == null || (match[2] == 'show') == listed.contains(name))) name,
          ];
        }
      }
      expect(names['src/components/dialog/dialog.dart'], ['MonoDialogVariant', 'showMonoDialog']);
      expect(names['src/feedback/moments.dart'], contains('MonoMomentEvent'));
      expect(names.values.expand((names) => names).where((name) => !name.contains('Mono')), isEmpty);
    },
  );

  test('exports/not-ready: a component with only a simple body stays '
      'private', () {
    component('button');
    component('card');
    final exports = exportsOf(root.path, baseFiles: [], excluded: {'card'});
    final text = exports.texts['lib/monorithm_ui.dart'];
    expect(text, contains('button.dart'));
    expect(text, isNot(contains('card.dart')));
  });

  test('exports/base: a file of the base is in the library, and a missing file '
      'is an error', () {
    write('lib/src/base/part.dart');
    final exports = exportsOf(
      root.path,
      baseFiles: ['src/base/part.dart show MonoPart', 'src/base/other.dart'],
      excluded: {},
    );
    expect(lines(exports, 'lib/monorithm_ui.dart').first, "export 'src/base/part.dart' show MonoPart;");
    expect(exports.missing, ['lib/src/base/other.dart']);
  });

  test('exports/missing: a folder with no public file is an error', () {
    write('lib/src/components/card/card_media.dart');
    final exports = exportsOf(root.path, baseFiles: [], excluded: {});
    expect(exports.missing, ['lib/src/components/card/card.dart']);
  });

  test('exports/pages: each page file is in the list, also with a word of Dart '
      'as its name', () {
    write('example/lib/pages/switch.dart');
    write('example/lib/pages/icons.dart');
    final text = exportsOf(root.path).texts['example/lib/pages.g.dart']!;
    expect(text, contains("import 'pages/switch.dart' as switch_page;"));
    expect(text, contains('  icons_page.page,\n  switch_page.page,\n'));
  });

  test('exports/check: a changed file, a missing file, and a file too many are '
      'differences', () {
    final exports = exportsOf(root.path, baseFiles: [], excluded: {});
    write('lib/monorithm_ui.dart', exports.texts['lib/monorithm_ui.dart']!);
    expect(differencesOf(exports, root.path), ['lib/icons.dart']);

    // The formatter can move a part of an export to the next line.
    write('lib/icons.dart', exports.texts['lib/icons.dart']!.replaceAll("'src", "\n    'src"));
    expect(differencesOf(exports, root.path), isEmpty);

    write('lib/monorithm_ui.dart', 'library;');
    write('lib/charts.dart');
    expect(differencesOf(exports, root.path), unorderedEquals(['lib/monorithm_ui.dart', 'lib/charts.dart']));
  });
}

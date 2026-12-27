// The export tool of monorithm_ui. It writes the files that are only lists of other files, from the folders of the
// source. Thus nobody edits them:
//   lib/monorithm_ui.dart      the theme, the tokens, the base, and each component that is not in a different library
//   lib/icons.dart             the icons
//   lib/charts.dart            the chart
//   lib/rich_text.dart         the long text and its editor
//   lib/media.dart             the audio, the video, the photos, and the documents
//   example/lib/pages.g.dart   the pages of the example app
//   test/common/field_cases.g.dart   the fields, for the common tests
//
//   dart run tool/exports.dart           write the files
//   dart run tool/exports.dart --check   fail if a file differs from the output, or if a source file is missing
//
// A component is lib/src/components/<name>/<name>.dart, and this file is its public API. The other files of its folder
// are private. A library with nothing to export has no file.
import 'dart:io';

/// The public files of the base, for lib/monorithm_ui.dart. A path starts in lib/, and `show` or `hide` can follow it,
/// for example `src/base/part.dart show MonoPart`.
const base = <String>[
  'src/app/mono_app.dart',
  'src/app/mono_page_route.dart show MonoPage, MonoPageMotion, MonoPageRoute',
  'src/app/mono_window.dart',
  'src/base/anchored_surface.dart show MonoOverlayController',
  'src/base/cross_fade.dart show MonoCrossFade',
  'src/base/destination.dart',
  'src/base/tone.dart',
  'src/feedback/feedback.g.dart show MonoMoment',
  'src/feedback/moments.dart hide emitMoment, momentsAt',
  'src/icons/mono_icon.dart show MonoIcon',
  'src/l10n/formats.dart',
  'src/l10n/localizations.dart',
  'src/l10n/money.dart',
];

/// The components that have only a simple body at this time. No library exports them.
const notReady = <String>{};

/// One library: its description, its files, and its components. With no components, it has each component that is not in
/// a different library.
typedef _Library = ({String description, List<String> files, Set<String>? components});

const _libraries = <String, _Library>{
  'lib/monorithm_ui.dart': (
    description: 'The Flutter package of the Monorithm Experience Language: the theme, the tokens, and the components.',
    files: [
      // These names are for the package only.
      'src/theme/mono_theme.dart hide ThemeScope, ThemeValues',
      'src/tokens/tokens.g.dart hide designVersion',
    ],
    components: null,
  ),
  'lib/icons.dart': (
    description: 'The icons of the design. An app gets only the drawings of the icons that it uses.',
    files: ['src/icons/icon_data.dart', 'src/icons/icons.g.dart'],
    components: {},
  ),
  'lib/charts.dart': (description: 'The chart of the design.', files: [], components: {'chart'}),
  'lib/rich_text.dart': (
    description: 'The long text of the design and its editor.',
    files: [],
    components: {'prose', 'rich_text_editor'},
  ),
  'lib/media.dart': (
    description: 'The media of the design: the audio, the video, the photos, and the documents.',
    files: [],
    components: {'audio_player', 'audio_recorder', 'document_viewer', 'feed_video', 'gallery', 'video_player'},
  ),
};

/// The result for the package in one folder.
typedef Exports = ({
  /// The text of each file, by its path. Null for a file that must not be there.
  Map<String, String?> texts,

  /// The source files that are missing.
  List<String> missing,
});

/// The export files of the package in the folder [root].
Exports exportsOf(String root, {List<String> baseFiles = base, Set<String> excluded = notReady}) {
  bool exists(String path) => File('$root/$path').existsSync();
  final missing = <String>[];

  final components = <String>[];
  for (final name in _names<Directory>('$root/lib/src/components')) {
    if (excluded.contains(name)) continue;
    final path = 'lib/src/components/$name/$name.dart';
    (exists(path) ? components : missing).add(exists(path) ? name : path);
  }
  final separate = {for (final library in _libraries.values) ...?library.components};

  final texts = <String, String?>{};
  // The main library is the last one, because its documentation names the other ones.
  for (final MapEntry(key: path, value: library) in _libraries.entries.toList().reversed) {
    final exports = <String>[
      for (final name in components)
        if (library.components?.contains(name) ?? !separate.contains(name)) "export 'src/components/$name/$name.dart';",
    ];
    for (final file in [...library.files, if (library.components == null) ...baseFiles]) {
      final [source, ...names] = file.split(' ');
      if (exists('lib/$source')) {
        exports.add("export '$source'${names.map((n) => ' $n').join()};");
      } else {
        missing.add('lib/$source');
      }
    }
    exports.sort();
    final others = [
      if (library.components == null)
        for (final MapEntry(key: other, value: (:description, files: _, components: _)) in _libraries.entries)
          if (texts[other] != null)
            '/// - `package:monorithm_ui/${other.substring(4)}`: ${RegExp('^[^.]*').stringMatch(description)}.',
    ];
    texts[path] = exports.isEmpty
        ? null
        : '''
/// ${library.description}
${others.isEmpty ? '' : '///\n/// These parts have their own import:\n///\n${others.join('\n')}\n'}library;

${exports.join('\n')}
''';
  }

  final pages = _names<File>('$root/example/lib/pages');
  texts['example/lib/pages.g.dart'] = pages.isEmpty
      ? null
      : '''
// Generated by tool/exports.dart from the files in example/lib/pages/. Do not edit.

import 'gallery.dart';
${[for (final name in pages) "import 'pages/$name.dart' as ${name}_page;"].join('\n')}

/// The pages of the gallery.
final List<GalleryPage> pages = [
${[for (final name in pages) '  ${name}_page.page,'].join('\n')}
];
''';

  final fields = [
    for (final name in _names<Directory>('$root/test/components'))
      if (exists('test/components/$name/field_case.dart')) name,
  ];
  texts['test/common/field_cases.g.dart'] = fields.isEmpty
      ? null
      : '''
// Generated by tool/exports.dart from the files field_case.dart in test/components/. Do not edit.

${[for (final name in fields) "import '../components/$name/field_case.dart' as ${name}_field;"].join('\n')}
import 'field_tests.dart';

/// Each field of the package, for the common tests.
final List<FieldCase<Object>> fieldCases = [
${[for (final name in fields) '  ${name}_field.fieldCase,'].join('\n')}
];
''';
  return (texts: texts, missing: missing);
}

/// The names of the folders or of the Dart files in [folder], with no extension and in the order of the alphabet.
List<String> _names<T extends FileSystemEntity>(String folder) {
  final directory = Directory(folder);
  if (!directory.existsSync()) return [];
  final names = [
    for (final entity in directory.listSync().whereType<T>())
      entity.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty),
  ];
  return [
    for (final name in names)
      if (!name.startsWith('.') && (T == Directory || name.endsWith('.dart')))
        name.replaceFirst(RegExp(r'\.dart$'), ''),
  ]..sort();
}

/// The files of [exports] in the folder [root] that differ from their text. The spaces and the line breaks are the work
/// of the formatter.
List<String> differencesOf(Exports exports, String root) {
  String words(String text) => text.replaceAll(RegExp(r'\s+'), ' ');
  return [
    for (final MapEntry(key: path, value: text) in exports.texts.entries)
      if (File('$root/$path') case final file)
        if (file.existsSync() != (text != null) || text != null && words(file.readAsStringSync()) != words(text)) path,
  ];
}

void main(List<String> args) {
  final exports = exportsOf('.');
  if (exports.missing.isNotEmpty) {
    stderr.writeln('exports: missing: ${exports.missing.join(', ')}');
  }
  final different = differencesOf(exports, '.');
  if (args.contains('--check')) {
    if (different.isNotEmpty) {
      stderr.writeln('exports: ${different.join(', ')} differs from the output. Run: dart run tool/exports.dart');
    }
    if (different.isNotEmpty || exports.missing.isNotEmpty) {
      exitCode = 1;
      return;
    }
    stdout.writeln('exports: the export files match the folders.');
    return;
  }
  for (final path in different) {
    final text = exports.texts[path];
    if (text == null) {
      File(path).deleteSync();
      stdout.writeln('exports: removed $path');
    } else {
      File(path).writeAsStringSync(text);
      // The format check does not include a generated file.
      if (!path.endsWith('.g.dart')) {
        final format = Process.runSync('dart', ['format', path]);
        if (format.exitCode != 0) stderr.write(format.stderr);
      }
      stdout.writeln('exports: wrote $path');
    }
  }
}

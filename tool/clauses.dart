// Finds the rules of a contract that no test names.
//
//   dart run tool/clauses.dart            each component that is in lib/src/components
//   dart run tool/clauses.dart button     one component
//
// Each MUST and each NEVER rule has a test whose name starts with the id of the rule, for example 'button/press ...'. One
// test can name two rules. A rule that does not apply to Flutter has a line in a test file of the component:
//
//   // n/a button/forced-colors: Flutter has no forced colors.
//
// The exit code is 1 when a rule is missing.
import 'dart:convert';
import 'dart:io';

void main(List<String> arguments) {
  final design = Directory('design/ir').listSync().whereType<Directory>().map((folder) => folder.path).toList()
    ..sort((a, b) => _version(a).compareTo(_version(b)));
  final contracts = '${design.last}/contracts';
  final names = arguments.isNotEmpty
      ? arguments.map((name) => name.replaceAll('-', '_')).toList()
      : [
          for (final folder in Directory('lib/src/components').listSync().whereType<Directory>())
            folder.uri.pathSegments.reversed.skip(1).first,
        ];
  var missing = 0;
  for (final name in names..sort()) {
    final id = name.replaceAll('_', '-');
    final file = File('$contracts/$id.json');
    if (!file.existsSync()) continue;
    final folder = Directory('test/components/$name');
    final tests = folder.existsSync()
        ? [
            for (final entry in folder.listSync(recursive: true).whereType<File>())
              if (entry.path.endsWith('.dart')) entry.readAsStringSync(),
          ].join('\n')
        : '';
    final contract = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final open = <String>[];
    for (final clause in (contract['clauses'] as List).cast<Map<String, dynamic>>()) {
      if (clause['level'] != 'MUST' && clause['level'] != 'NEVER') continue;
      final rule = clause['id'] as String;
      if (!RegExp('${RegExp.escape(rule)}(?![a-z0-9-])').hasMatch(tests)) open.add('  $rule  ${clause['text']}');
    }
    missing += open.length;
    stdout.writeln('$name: ${open.isEmpty ? 'each rule has a test' : '${open.length} rules have no test'}');
    open.forEach(stdout.writeln);
  }
  if (missing > 0) exitCode = 1;
}

int _version(String path) {
  final parts = path.split('/').last.split('.').map(int.parse).toList();
  return parts[0] * 1000000 + parts[1] * 1000 + parts[2];
}

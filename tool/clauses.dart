// Finds the rules of a contract with no test and with no reason.
//
//   dart run tool/clauses.dart            each component that is in lib/src/components
//   dart run tool/clauses.dart button     one component
//
// Each MUST and each NEVER rule has a test whose name has the id of the rule, for example 'button/press: ...'. One test can
// name two rules, and it can be in each folder of test/. An id in a comment does not count. A rule that does not apply to
// Flutter has a line with a reason in a test file of the component:
//
//   // n/a button/forced-colors: Flutter has no forced colors.
//
// Such a line with a rule that the contract does not have is an error too, because the design removed or renamed the rule.
//
// The exit code is 1 when there is an error.
import 'dart:convert';
import 'dart:io';

/// The rules that a test file has in the names of its tests, and the rules of its n/a lines by the number of the line.
typedef RulesInFile = ({Set<String> tests, Map<int, String> reasons});

/// A comment or a text of Dart. The text comes in one piece, thus a `//` in it does not start a comment.
final commentOrText = RegExp(
  r'//.*|/\*[\s\S]*?\*/'
  r"|r?'''[\s\S]*?'''|r'[^'\n]*'|'(?:\\.|[^'\\\n])*'"
  r'|r?"""[\s\S]*?"""|r"[^"\n]*"|"(?:\\.|[^"\\\n])*"',
);

/// A comment, a text, a word, or a different sign.
final _token = RegExp('${commentOrText.pattern}|\\w+|\\S');
final _reason = RegExp(r'^// n/a ([a-z0-9-]+/[a-z0-9-]+): \S');
final _id = RegExp(r'[a-z0-9-]+/[a-z0-9-]+');

/// Reads the rules in the [text] of a test file.
RulesInFile rulesIn(String text) {
  final tests = <String>{};
  final reasons = <int, String>{};
  var previous = '';
  var isName = false;
  for (final match in _token.allMatches(text)) {
    final token = match[0]!;
    if (token.startsWith('//') || token.startsWith('/*')) {
      final rule = _reason.firstMatch(token)?[1];
      if (rule != null) reasons['\n'.allMatches(text.substring(0, match.start)).length + 1] = rule;
      continue;
    }
    // The name of a test is the first text after a parenthesis. A long name has more than one text.
    final isText = token.endsWith("'") || token.endsWith('"');
    isName = isText && (isName || previous == '(');
    if (isName) tests.addAll([for (final id in _id.allMatches(token)) id[0]!]);
    previous = token;
  }
  return (tests: tests, reasons: reasons);
}

/// The errors of one [component], for example `icon_button`. [clauses] has the rules of its contract, and [files] has the
/// rules in each test file by its path.
List<String> problemsOf(String component, List<Map<String, dynamic>> clauses, Map<String, RulesInFile> files) {
  final own = {
    for (final MapEntry(:key, :value) in files.entries)
      if (key.startsWith('test/components/$component/')) key: value.reasons,
  };
  final done = {for (final file in files.values) ...file.tests, for (final reasons in own.values) ...reasons.values};
  final rules = {for (final clause in clauses) clause['id'] as String};
  return [
    for (final {'id': String id, 'level': String level, 'text': String text} in clauses)
      if ((level == 'MUST' || level == 'NEVER') && !done.contains(id)) '$id has no test and no reason: $text',
    for (final MapEntry(key: path, value: reasons) in own.entries)
      for (final MapEntry(key: line, value: rule) in reasons.entries)
        if (!rules.contains(rule)) '$path:$line: the contract has no rule $rule, thus remove this n/a line',
  ];
}

void main(List<String> arguments) {
  final design = Directory('design/ir').listSync().whereType<Directory>().map((folder) => folder.path).toList()
    ..sort((a, b) => _version(a).compareTo(_version(b)));
  final names = arguments.isNotEmpty
      ? arguments.map((name) => name.replaceAll('-', '_')).toList()
      : [
          for (final folder in Directory('lib/src/components').listSync().whereType<Directory>())
            folder.uri.pathSegments.reversed.skip(1).first,
        ];
  final files = {
    for (final file in Directory('test').listSync(recursive: true).whereType<File>())
      if (file.path.endsWith('.dart')) file.path: rulesIn(file.readAsStringSync()),
  };
  for (final name in names..sort()) {
    final file = File('${design.last}/contracts/${name.replaceAll('_', '-')}.json');
    final problems = file.existsSync()
        ? problemsOf(
            name,
            ((jsonDecode(file.readAsStringSync()) as Map<String, dynamic>)['clauses'] as List).cast(),
            files,
          )
        : ['the design has no contract with this name'];
    stdout.writeln('$name: ${problems.isEmpty ? 'each rule has a test or a reason' : 'errors: ${problems.length}'}');
    for (final problem in problems) {
      stdout.writeln('  $problem');
    }
    if (problems.isNotEmpty) exitCode = 1;
  }
}

int _version(String path) {
  final parts = path.split('/').last.split('.').map(int.parse).toList();
  return parts[0] * 1000000 + parts[1] * 1000 + parts[2];
}
